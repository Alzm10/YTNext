#import "YTKACEBackupManager.h"
#import "BackupSettingsValidation.h"
#import "BackupArchiveValidation.h"
#import "DownloadLog.h"
#import "../../Runtime/Preferences.h"
#import "../../Runtime/Localization.h"

#include <fcntl.h>
#include <sys/stat.h>
#include <zlib.h>

static NSString * const YTKACEBackupErrorDomain = @"YTKACEBackup";

static NSError *YTKACEBackupError(NSInteger code, NSString *message) {
    return [NSError errorWithDomain:YTKACEBackupErrorDomain code:code
        userInfo:@{NSLocalizedDescriptionKey: message ?: @"Backup failed"}];
}

static NSError *YTKACEBackupException(NSException *exception) {
    NSString *message = exception.reason.length != 0
        ? exception.reason : @"The backup file could not be written";
    return YTKACEBackupError(13, message);
}

static NSData *YTKACEReadData(NSFileHandle *handle,
                              NSUInteger length,
                              NSError **error) {
    @try {
        return [handle readDataOfLength:length];
    } @catch (NSException *exception) {
        if (error != NULL) *error = YTKACEBackupException(exception);
        return nil;
    }
}

static BOOL YTKACEWriteData(NSFileHandle *handle,
                            NSData *data,
                            NSError **error) {
    @try {
        [handle writeData:data];
        return YES;
    } @catch (NSException *exception) {
        if (error != NULL) *error = YTKACEBackupException(exception);
        return NO;
    }
}

static void YTKACEAppend16(NSMutableData *data, uint16_t value) {
    uint8_t bytes[] = {(uint8_t)value, (uint8_t)(value >> 8)};
    [data appendBytes:bytes length:sizeof(bytes)];
}

static void YTKACEAppend32(NSMutableData *data, uint32_t value) {
    uint8_t bytes[] = {
        (uint8_t)value, (uint8_t)(value >> 8),
        (uint8_t)(value >> 16), (uint8_t)(value >> 24)
    };
    [data appendBytes:bytes length:sizeof(bytes)];
}

static void YTKACEAppend64(NSMutableData *data, uint64_t value) {
    uint8_t bytes[] = {
        (uint8_t)value, (uint8_t)(value >> 8),
        (uint8_t)(value >> 16), (uint8_t)(value >> 24),
        (uint8_t)(value >> 32), (uint8_t)(value >> 40),
        (uint8_t)(value >> 48), (uint8_t)(value >> 56)
    };
    [data appendBytes:bytes length:sizeof(bytes)];
}

static NSString *YTKACERelativePath(NSURL *URL, NSURL *baseURL) {
    NSString *path = URL.URLByResolvingSymlinksInPath.path.stringByStandardizingPath;
    NSString *base = baseURL.URLByResolvingSymlinksInPath.path.stringByStandardizingPath;
    NSString *prefix = [base stringByAppendingString:@"/"];
    if (![path hasPrefix:prefix]) return nil;
    return [path substringFromIndex:prefix.length];
}

static NSDictionary *YTKACEBackupSettings(void) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSString *bundleID = NSBundle.mainBundle.bundleIdentifier;
    // dictionaryRepresentation is the reliable source: preferences are written
    // through standardUserDefaults, and persistentDomainForName: returns nil for
    // the app's own domain here, which produced an empty backup plist.
    NSMutableDictionary *domain =
        [[defaults dictionaryRepresentation] mutableCopy] ?: [NSMutableDictionary dictionary];
    if (bundleID.length != 0) {
        NSDictionary *persistent = [defaults persistentDomainForName:bundleID];
        if ([persistent isKindOfClass:NSDictionary.class]) {
            [domain addEntriesFromDictionary:persistent];
        }
    }
    NSMutableDictionary *settings = [NSMutableDictionary dictionary];
    [domain enumerateKeysAndObjectsUsingBlock:^(NSString *key, id value, BOOL *stop) {
        (void)stop;
        if (!YTNextBackupOwnsPreferenceKey(key)) return;
        if (![NSPropertyListSerialization propertyList:value
                                     isValidForFormat:NSPropertyListXMLFormat_v1_0]) {
            return;
        }
        settings[key] = value;
    }];
    YTKACEDownloadLog(@"backup", @"captured %lu settings",
                      (unsigned long)settings.count);
    return settings;
}

static void YTKACEApplyBackupSettings(NSDictionary *settings) {
    if (settings == nil) return;
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    // A restore replaces YTKACE's settings: ones the backup doesn't have go
    // back to their defaults instead of staying as they were.
    NSUInteger cleared = 0;
    for (NSString *key in [defaults dictionaryRepresentation].allKeys) {
        if (YTNextBackupOwnsPreferenceKey(key) && settings[key] == nil) {
            [defaults removeObjectForKey:key];
            cleared++;
        }
    }
    __block NSUInteger applied = 0;
    [settings enumerateKeysAndObjectsUsingBlock:^(NSString *key, id value, BOOL *stop) {
        (void)stop;
        [defaults setObject:value forKey:key];
        applied++;
    }];
    [defaults synchronize];
    YTKACEDownloadLog(@"backup", @"restored %lu of %lu settings, cleared %lu",
                      (unsigned long)applied, (unsigned long)settings.count, (unsigned long)cleared);
}

static uint32_t YTKACECRCAndSize(NSURL *URL, uint64_t *size, NSError **error) {
    NSFileHandle *handle = [NSFileHandle fileHandleForReadingFromURL:URL error:error];
    if (handle == nil) return 0;
    __strong NSError *failure = nil;
    uLong crc = crc32(0L, Z_NULL, 0);
    uint64_t total = 0;
    while (true) {
        @autoreleasepool {
            NSError *readError = nil;
            NSData *chunk = YTKACEReadData(handle, 4 * 1024 * 1024, &readError);
            failure = readError;
            if (chunk.length == 0) break;
            crc = crc32(crc, (const Bytef *)chunk.bytes, (uInt)chunk.length);
            total += chunk.length;
        }
    }
    [handle closeFile];
    if (failure != nil) {
        if (error) *error = failure;
        return 0;
    }
    *size = total;
    return (uint32_t)crc;
}

static BOOL YTKACECopyFileToHandle(NSURL *URL, NSFileHandle *output, NSError **error) {
    NSFileHandle *input = [NSFileHandle fileHandleForReadingFromURL:URL error:error];
    if (input == nil) return NO;
    __strong NSError *failure = nil;
    while (true) {
        @autoreleasepool {
            NSError *operationError = nil;
            NSData *chunk = YTKACEReadData(input, 4 * 1024 * 1024, &operationError);
            if (chunk.length != 0) YTKACEWriteData(output, chunk, &operationError);
            failure = operationError;
            if (chunk.length == 0 || failure != nil) break;
        }
    }
    [input closeFile];
    if (failure != nil && error) *error = failure;
    return failure == nil;
}

static BOOL YTKACEWriteZip(NSURL *outputURL,
                           NSArray<NSDictionary *> *entries,
                           NSError **error) {
    NSFileManager *manager = NSFileManager.defaultManager;
    [manager removeItemAtURL:outputURL error:nil];
    [manager createFileAtPath:outputURL.path contents:nil attributes:nil];
    NSFileHandle *output = [NSFileHandle fileHandleForWritingToURL:outputURL error:error];
    if (output == nil) return NO;
    NSMutableArray<NSDictionary *> *central = [NSMutableArray array];
    for (NSDictionary *entry in entries) {
        NSURL *URL = entry[@"url"];
        NSData *name = [entry[@"name"] dataUsingEncoding:NSUTF8StringEncoding];
        if (name.length > UINT16_MAX) {
            if (error != NULL) *error = YTKACEBackupError(3, @"A backup path is too long");
            [output closeFile];
            return NO;
        }
        uint64_t size = 0;
        uint32_t crc = YTKACECRCAndSize(URL, &size, error);
        if (error != NULL && *error != nil) {
            [output closeFile];
            return NO;
        }
        uint64_t offset64 = output.offsetInFile;
        BOOL largeFile = size >= UINT32_MAX;
        NSMutableData *extra = [NSMutableData data];
        if (largeFile) {
            YTKACEAppend16(extra, 0x0001);
            YTKACEAppend16(extra, 16);
            YTKACEAppend64(extra, size);
            YTKACEAppend64(extra, size);
        }
        NSMutableData *header = [NSMutableData data];
        YTKACEAppend32(header, 0x04034b50);
        YTKACEAppend16(header, largeFile ? 45 : 20);
        YTKACEAppend16(header, 0x0800);
        YTKACEAppend16(header, 0);
        YTKACEAppend16(header, 0);
        YTKACEAppend16(header, 0);
        YTKACEAppend32(header, crc);
        YTKACEAppend32(header, largeFile ? UINT32_MAX : (uint32_t)size);
        YTKACEAppend32(header, largeFile ? UINT32_MAX : (uint32_t)size);
        YTKACEAppend16(header, (uint16_t)name.length);
        YTKACEAppend16(header, (uint16_t)extra.length);
        [header appendData:name];
        [header appendData:extra];
        if (!YTKACEWriteData(output, header, error)) {
            [output closeFile];
            return NO;
        }
        if (!YTKACECopyFileToHandle(URL, output, error)) {
            [output closeFile];
            return NO;
        }
        [central addObject:@{
            @"name": name, @"crc": @(crc), @"size": @(size),
            @"offset": @(offset64)
        }];
    }
    uint64_t centralOffset = output.offsetInFile;
    BOOL needsZip64 = central.count >= UINT16_MAX || centralOffset >= UINT32_MAX;
    for (NSDictionary *entry in central) {
        NSData *name = entry[@"name"];
        uint64_t size = [entry[@"size"] unsignedLongLongValue];
        uint64_t offset = [entry[@"offset"] unsignedLongLongValue];
        BOOL largeFile = size >= UINT32_MAX;
        BOOL largeOffset = offset >= UINT32_MAX;
        BOOL largeEntry = largeFile || largeOffset;
        needsZip64 = needsZip64 || largeEntry;
        NSMutableData *extra = [NSMutableData data];
        if (largeEntry) {
            NSMutableData *values = [NSMutableData data];
            if (largeFile) {
                YTKACEAppend64(values, size);
                YTKACEAppend64(values, size);
            }
            if (largeOffset) YTKACEAppend64(values, offset);
            YTKACEAppend16(extra, 0x0001);
            YTKACEAppend16(extra, (uint16_t)values.length);
            [extra appendData:values];
        }
        NSMutableData *record = [NSMutableData data];
        YTKACEAppend32(record, 0x02014b50);
        YTKACEAppend16(record, largeEntry ? 45 : 20);
        YTKACEAppend16(record, largeEntry ? 45 : 20);
        YTKACEAppend16(record, 0x0800);
        YTKACEAppend16(record, 0);
        YTKACEAppend16(record, 0);
        YTKACEAppend16(record, 0);
        YTKACEAppend32(record, [entry[@"crc"] unsignedIntValue]);
        YTKACEAppend32(record, largeFile ? UINT32_MAX : (uint32_t)size);
        YTKACEAppend32(record, largeFile ? UINT32_MAX : (uint32_t)size);
        YTKACEAppend16(record, (uint16_t)name.length);
        YTKACEAppend16(record, (uint16_t)extra.length);
        YTKACEAppend16(record, 0);
        YTKACEAppend16(record, 0);
        YTKACEAppend16(record, 0);
        YTKACEAppend32(record, 0);
        YTKACEAppend32(record, largeOffset ? UINT32_MAX : (uint32_t)offset);
        [record appendData:name];
        [record appendData:extra];
        if (!YTKACEWriteData(output, record, error)) {
            [output closeFile];
            return NO;
        }
    }
    uint64_t centralSize = output.offsetInFile - centralOffset;
    needsZip64 = needsZip64 || centralSize >= UINT32_MAX;
    if (needsZip64) {
        uint64_t zip64Offset = output.offsetInFile;
        NSMutableData *zip64 = [NSMutableData data];
        YTKACEAppend32(zip64, 0x06064b50);
        YTKACEAppend64(zip64, 44);
        YTKACEAppend16(zip64, 45);
        YTKACEAppend16(zip64, 45);
        YTKACEAppend32(zip64, 0);
        YTKACEAppend32(zip64, 0);
        YTKACEAppend64(zip64, central.count);
        YTKACEAppend64(zip64, central.count);
        YTKACEAppend64(zip64, centralSize);
        YTKACEAppend64(zip64, centralOffset);
        if (!YTKACEWriteData(output, zip64, error)) {
            [output closeFile];
            return NO;
        }
        NSMutableData *locator = [NSMutableData data];
        YTKACEAppend32(locator, 0x07064b50);
        YTKACEAppend32(locator, 0);
        YTKACEAppend64(locator, zip64Offset);
        YTKACEAppend32(locator, 1);
        if (!YTKACEWriteData(output, locator, error)) {
            [output closeFile];
            return NO;
        }
    }
    NSMutableData *end = [NSMutableData data];
    YTKACEAppend32(end, 0x06054b50);
    YTKACEAppend16(end, 0);
    YTKACEAppend16(end, 0);
    YTKACEAppend16(end, needsZip64 ? UINT16_MAX : (uint16_t)central.count);
    YTKACEAppend16(end, needsZip64 ? UINT16_MAX : (uint16_t)central.count);
    YTKACEAppend32(end, needsZip64 ? UINT32_MAX : (uint32_t)centralSize);
    YTKACEAppend32(end, needsZip64 ? UINT32_MAX : (uint32_t)centralOffset);
    YTKACEAppend16(end, 0);
    if (!YTKACEWriteData(output, end, error)) {
        [output closeFile];
        return NO;
    }
    [output closeFile];
    return YES;
}

static uint64_t YTKACEBackupSize(NSArray<NSDictionary *> *entries) {
    uint64_t total = 0;
    for (NSDictionary *entry in entries) {
        @autoreleasepool {
            NSNumber *size = nil;
            [entry[@"url"] getResourceValue:&size forKey:NSURLFileSizeKey error:nil];
            uint64_t value = size.unsignedLongLongValue;
            if (UINT64_MAX - total < value) return UINT64_MAX;
            total += value;
        }
    }
    return total;
}

static BOOL YTKACEHasBackupSpace(NSURL *URL,
                                 uint64_t required,
                                 NSError **error) {
    NSNumber *available = nil;
    [URL getResourceValue:&available
                   forKey:NSURLVolumeAvailableCapacityForImportantUsageKey
                    error:nil];
    if (available == nil) return YES;
    uint64_t reserve = 128ULL * 1024ULL * 1024ULL;
    if (required <= UINT64_MAX - reserve &&
        available.unsignedLongLongValue >= required + reserve) return YES;
    if (error != NULL) {
        *error = YTKACEBackupError(14, @"Not enough free space to create the backup");
    }
    return NO;
}

static NSArray<NSDictionary *> *YTKACEBackupEntries(BOOL includeDownloads, NSURL *staging,
                                                    NSError **error) {
    NSFileManager *manager = NSFileManager.defaultManager;
    NSURL *root = YTKACEApplicationSupportDirectory();
    NSURL *settingsURL = [staging URLByAppendingPathComponent:@"SettingsBackup.plist"];
    NSData *settings = [NSPropertyListSerialization dataWithPropertyList:YTKACEBackupSettings()
        format:NSPropertyListXMLFormat_v1_0 options:0 error:error];
    if (settings == nil) return nil;
    if (settings.length > YTNextMaximumSettingsBytes) {
        if (error) *error = YTKACEBackupError(6, @"Settings exceed the backup archive limits.");
        return nil;
    }
    if (![settings writeToURL:settingsURL options:NSDataWritingAtomic error:error]) return nil;
    NSMutableArray<NSDictionary *> *entries = [NSMutableArray arrayWithObject:@{
        @"url": settingsURL, @"name": @"SettingsBackup.plist"
    }];
    if (!includeDownloads) return entries;
    NSURL *downloads = [root URLByAppendingPathComponent:@"Downloads" isDirectory:YES];
    if (![manager fileExistsAtPath:downloads.path]) return entries;
    __block NSError *walkError = nil;
    NSDirectoryEnumerator<NSURL *> *items = [manager enumeratorAtURL:downloads
        includingPropertiesForKeys:@[NSURLIsRegularFileKey, NSURLIsSymbolicLinkKey]
        options:NSDirectoryEnumerationSkipsHiddenFiles errorHandler:^BOOL(NSURL *URL, NSError *failure) {
            (void)URL;
            walkError = failure;
            return NO;
        }];
    NSMutableSet *files = [NSMutableSet set];
    NSMutableDictionary *directories = [NSMutableDictionary dictionary];
    for (NSURL *URL in items) {
        NSNumber *regular = nil, *link = nil;
        if (![URL getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:error] ||
            ![URL getResourceValue:&regular forKey:NSURLIsRegularFileKey error:error]) return nil;
        if (link.boolValue) {
            if (error) *error = YTKACEBackupError(10, @"The media library contains a symbolic link.");
            return nil;
        }
        if (!regular.boolValue) continue;
        NSString *relative = YTKACERelativePath(URL, downloads);
        NSString *name = relative.length ? [@"Downloads" stringByAppendingPathComponent:relative] : nil;
        NSData *encoded = [name dataUsingEncoding:NSUTF8StringEncoding];
        NSString *target = encoded.length <= 4096 ? YTNextBackupArchivePath(encoded) : nil;
        if (target == nil || !YTNextZipRecordPath(target, files, directories)) {
            if (error) *error = YTKACEBackupError(10, @"The media library contains an unsupported or duplicate backup path.");
            return nil;
        }
        [entries addObject:@{@"url": URL, @"name": name}];
        if (entries.count > YTNextMaximumArchiveEntries) {
            if (error) *error = YTKACEBackupError(14, @"This library contains too many backup files.");
            return nil;
        }
    }
    if (walkError || items == nil) {
        if (error) *error = walkError ?: YTKACEBackupError(17, @"The media library could not be read.");
        return nil;
    }
    return entries;
}

static BOOL YTNextStageBackupEntry(NSFileHandle *input, NSDictionary *entry, NSURL *root,
                                   NSError **error) {
    NSURL *file = [root URLByAppendingPathComponent:entry[@"path"] isDirectory:NO];
    if (![NSFileManager.defaultManager createDirectoryAtURL:file.URLByDeletingLastPathComponent
        withIntermediateDirectories:YES attributes:nil error:error]) return NO;

    int descriptor = open(file.fileSystemRepresentation, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0600);
    if (descriptor == -1) {
        if (error) *error = YTKACEBackupError(13, @"A temporary restore file could not be created.");
        return NO;
    }
    NSFileHandle *output = [[NSFileHandle alloc] initWithFileDescriptor:descriptor closeOnDealloc:YES];
    if (![input seekToOffset:[entry[@"offset"] unsignedLongLongValue] error:error]) return NO;
    uint64_t remaining = [entry[@"size"] unsignedLongLongValue];
    uLong crc = crc32(0L, Z_NULL, 0);
    __strong NSError *failure = nil;
    while (remaining) {
        @autoreleasepool {
            NSError *operationError = nil;
            NSUInteger amount = (NSUInteger)MIN(1024ULL * 1024, remaining);
            NSData *chunk = [input readDataUpToLength:amount error:&operationError];
            if (chunk.length != amount) {
                failure = operationError ?: YTKACEBackupError(11, @"The backup data is incomplete.");
                break;
            }
            if (![output writeData:chunk error:&operationError]) {
                failure = operationError;
                break;
            }
            crc = crc32(crc, (const Bytef *)chunk.bytes, (uInt)amount);
            remaining -= amount;
        }
    }
    if (remaining != 0 || (uint32_t)crc != [entry[@"crc"] unsignedIntValue]) {
        if (error) *error = failure ?: YTKACEBackupError(12, @"A backup file failed its checksum.");
        return NO;
    }
    return [output closeAndReturnError:error];
}

static BOOL YTKACEExtractStoredZip(NSURL *URL, NSURL *destination, NSError **error) {
    if (!URL.isFileURL) {
        if (error) *error = YTKACEBackupError(8, @"Select a local YTNext backup file.");
        return NO;
    }
    int descriptor = open(URL.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_NONBLOCK);
    if (descriptor == -1) {
        if (error) *error = YTKACEBackupError(8, @"The backup file could not be opened.");
        return NO;
    }
    NSFileHandle *input = [[NSFileHandle alloc] initWithFileDescriptor:descriptor closeOnDealloc:YES];
    struct stat info;
    if (fstat(descriptor, &info) == -1 || !S_ISREG(info.st_mode) || info.st_size < 0) {
        if (error) *error = YTKACEBackupError(8, @"The backup must be a regular file.");
        return NO;
    }
    uint64_t required = 0;
    NSArray<NSDictionary *> *entries = YTNextReadBackupArchive(input, (uint64_t)info.st_size,
                                                               &required, error);
    if (entries == nil) return NO;
    NSNumber *available = nil;
    if (![destination getResourceValue:&available forKey:NSURLVolumeAvailableCapacityKey error:nil] ||
        available == nil || available.longLongValue < 0) {
        if (error) *error = YTKACEBackupError(14, @"Free storage could not be checked.");
        return NO;
    }
    if (!YTNextHasRestoreSpace(available.unsignedLongLongValue, required)) {
        if (error) *error = YTKACEBackupError(14, @"Not enough free storage to stage this backup.");
        return NO;
    }
    for (NSDictionary *entry in entries) {
        if (!YTNextStageBackupEntry(input, entry, destination, error)) return NO;
    }
    return [input closeAndReturnError:error];
}

static BOOL YTKACERestoreDownloads(NSURL *source, NSURL *destination, NSError **error) {
    NSFileManager *manager = NSFileManager.defaultManager;
    __block NSError *enumerationError = nil;
    NSDirectoryEnumerator<NSURL *> *items = [manager enumeratorAtURL:source
        includingPropertiesForKeys:@[NSURLIsDirectoryKey] options:0
        errorHandler:^BOOL(NSURL *URL, NSError *failure) {
            (void)URL;
            enumerationError = failure;
            return NO;
        }];
    for (NSURL *URL in items) {
        NSNumber *directory = nil;
        [URL getResourceValue:&directory forKey:NSURLIsDirectoryKey error:nil];
        if (directory.boolValue) continue;
        NSString *relative = YTKACERelativePath(URL, source);
        NSArray<NSString *> *components = relative.pathComponents;
        NSUInteger categoryIndex = NSNotFound;
        NSString *category = nil;
        for (NSUInteger index = 0; index < components.count; index++) {
            for (NSString *candidate in @[@"Video", @"Audio", @"Shorts"]) {
                if ([components[index] caseInsensitiveCompare:candidate] == NSOrderedSame) {
                    categoryIndex = index;
                    category = candidate;
                    break;
                }
            }
            if (categoryIndex != NSNotFound) break;
        }
        if (categoryIndex == NSNotFound || categoryIndex + 1 >= components.count) continue;
        NSURL *target = [destination URLByAppendingPathComponent:category isDirectory:YES];
        for (NSUInteger index = categoryIndex + 1; index < components.count; index++) {
            target = [target URLByAppendingPathComponent:components[index]];
        }
        if (![manager createDirectoryAtURL:target.URLByDeletingLastPathComponent
               withIntermediateDirectories:YES attributes:nil error:error]) return NO;
        BOOL isDirectory = NO;
        if ([manager fileExistsAtPath:target.path isDirectory:&isDirectory]) {
            if (isDirectory) {
                if (error != NULL) *error = YTKACEBackupError(16,
                    @"A restored file conflicts with an existing library folder");
                return NO;
            }
            if (![manager replaceItemAtURL:target withItemAtURL:URL
                backupItemName:nil options:NSFileManagerItemReplacementUsingNewMetadataOnly
                resultingItemURL:NULL error:error]) return NO;
        } else if (![manager moveItemAtURL:URL toURL:target error:error]) {
            return NO;
        }
    }
    if (enumerationError != nil || items == nil) {
        if (error != NULL) *error = enumerationError ?:
            YTKACEBackupError(17, @"The restored library could not be read");
        return NO;
    }
    return YES;
}

static dispatch_queue_t YTNextBackupQueue(void) {
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        queue = dispatch_queue_create("com.ytnext.backup", DISPATCH_QUEUE_SERIAL_WITH_AUTORELEASE_POOL);
    });
    return queue;
}

@implementation YTKACEBackupManager

+ (void)createBackupWithCompletion:(YTKACEBackupCreationCompletion)completion {
    [self createBackupIncludingDownloads:YES completion:completion];
}

+ (void)createBackupIncludingDownloads:(BOOL)includeDownloads
                            completion:(YTKACEBackupCreationCompletion)completion {
    dispatch_async(YTNextBackupQueue(), ^{
        @autoreleasepool {
            NSError *error = nil;
            NSFileManager *manager = NSFileManager.defaultManager;
            NSURL *URL = nil;
            @try {
                NSURL *backups = [[NSURL fileURLWithPath:NSTemporaryDirectory()
                                              isDirectory:YES]
                    URLByAppendingPathComponent:@"YTKACEBackups" isDirectory:YES];
                backups = [backups URLByAppendingPathComponent:NSUUID.UUID.UUIDString
                                                   isDirectory:YES];
                [manager createDirectoryAtURL:backups
                  withIntermediateDirectories:YES attributes:nil error:&error];
                NSDateFormatter *formatter = [NSDateFormatter new];
                formatter.dateFormat = @"yyyyMMdd-HHmmss";
                NSString *name = [NSString stringWithFormat:@"YTKACE-%@-%@.zip",
                    includeDownloads ? @"Backup" : @"Settings", [formatter stringFromDate:NSDate.date]];
                URL = error == nil ? [backups URLByAppendingPathComponent:name] : nil;
                NSArray *entries = error == nil ? YTKACEBackupEntries(includeDownloads, backups, &error) : nil;
                uint64_t size = entries == nil ? 0 : YTKACEBackupSize(entries);
                if (entries.count > YTNextMaximumArchiveEntries ||
                    size > YTNextMaximumArchiveBytes - entries.count * 8400 - 98) {
                    error = YTKACEBackupError(14, @"This library exceeds the backup archive limits.");
                }
                if (error != nil || (entries != nil && !YTKACEHasBackupSpace(backups, size, &error))) {
                    entries = nil;
                }
                if (entries != nil && !YTKACEWriteZip(URL, entries, &error)) URL = nil;
                [manager removeItemAtURL:[backups URLByAppendingPathComponent:@"SettingsBackup.plist"]
                                   error:nil];
                if (URL == nil || error != nil) [manager removeItemAtURL:backups error:nil];
            } @catch (NSException *exception) {
                error = YTKACEBackupException(exception);
                if (URL != nil) [manager removeItemAtURL:URL error:nil];
                URL = nil;
            }
            if (error != nil) URL = nil;
            dispatch_async(dispatch_get_main_queue(), ^{ completion(URL, error); });
        }
    });
}

+ (void)restoreBackupFromURL:(NSURL *)URL
                  completion:(YTKACEBackupRestoreCompletion)completion {
    dispatch_async(YTNextBackupQueue(), ^{
        NSFileManager *manager = NSFileManager.defaultManager;
        NSError *error = nil;
        NSURL *temporary = [YTKACEApplicationSupportDirectory()
            URLByAppendingPathComponent:[@"Restore-" stringByAppendingString:NSUUID.UUID.UUIDString]
                             isDirectory:YES];
        if ([manager createDirectoryAtURL:temporary withIntermediateDirectories:NO
            attributes:@{NSFilePosixPermissions: @0700} error:&error] &&
            YTKACEExtractStoredZip(URL, temporary, &error)) {
            NSURL *settingsURL = [temporary URLByAppendingPathComponent:@"SettingsBackup.plist"];
            NSDictionary *settings = nil;
            if ([manager fileExistsAtPath:settingsURL.path]) {
                settings = [NSDictionary dictionaryWithContentsOfURL:settingsURL];
                if (!YTNextBackupSettingsAreValid(settings)) {
                    error = YTKACEBackupError(15,
                        YTKACELocalized(@"The backup has invalid or non-YTNext settings"));
                }
            }
            if (error == nil) {
                NSURL *restoredDownloads = [temporary URLByAppendingPathComponent:@"Downloads"
                                                                       isDirectory:YES];
                NSURL *downloads = [YTKACEApplicationSupportDirectory()
                    URLByAppendingPathComponent:@"Downloads" isDirectory:YES];
                if ([manager fileExistsAtPath:restoredDownloads.path]) {
                    if ([manager createDirectoryAtURL:downloads withIntermediateDirectories:YES
                                          attributes:nil error:&error]) {
                        YTKACERestoreDownloads(restoredDownloads, downloads, &error);
                    }
                }
                if (error == nil) YTKACEApplyBackupSettings(settings);
            }
        }
        [manager removeItemAtURL:temporary error:nil];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (error == nil) {
                [NSNotificationCenter.defaultCenter
                    postNotificationName:@"YTKACEDownloadLibraryChanged" object:nil];
            }
            completion(error);
        });
    });
}

@end
