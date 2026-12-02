#import <Foundation/Foundation.h>
#include <stdint.h>
#include <zlib.h>

// Limits apply before extraction. The current and legacy exporters use stored ZIP.
static const uint64_t YTNextMaximumArchiveBytes = 64ULL * 1024 * 1024 * 1024;
static const uint64_t YTNextMaximumSettingsBytes = 4ULL * 1024 * 1024;
static const NSUInteger YTNextMaximumArchiveEntries = 20000;
static const uint64_t YTNextRestoreSpaceReserve = 128ULL * 1024 * 1024;

typedef struct {
    uint64_t offset;
    uint64_t length;
    uint64_t count;
} YTNextZipDirectory;

typedef struct {
    uint64_t size;
    uint64_t compressed;
    uint64_t localOffset;
} YTNextZipEntryBounds;

static inline uint16_t YTNextZip16(const uint8_t *bytes) {
    return (uint16_t)(bytes[0] | (bytes[1] << 8));
}

static inline uint32_t YTNextZip32(const uint8_t *bytes) {
    return (uint32_t)bytes[0] | ((uint32_t)bytes[1] << 8) |
        ((uint32_t)bytes[2] << 16) | ((uint32_t)bytes[3] << 24);
}

static inline uint64_t YTNextZip64(const uint8_t *bytes) {
    return YTNextZip32(bytes) | ((uint64_t)YTNextZip32(bytes + 4) << 32);
}

static inline NSError *YTNextInvalidArchive(NSString *message) {
    return [NSError errorWithDomain:@"YTKACEBackup" code:8
        userInfo:@{NSLocalizedDescriptionKey: message}];
}

static inline NSData *YTNextZipRead(NSFileHandle *input, uint64_t offset, NSUInteger count,
                                    uint64_t end) {
    if (offset > end || count > end - offset) return nil;
    if (![input seekToOffset:offset error:nil]) return nil;
    NSData *data = [input readDataUpToLength:count error:nil];
    return data.length == count ? data : nil;
}

static inline BOOL YTNextZipReadDirectory(NSFileHandle *input, uint64_t length,
                                          YTNextZipDirectory *directory) {
    if (length < 22 || length > YTNextMaximumArchiveBytes) return NO;
    uint64_t endOffset = length - 22;
    NSData *end = YTNextZipRead(input, endOffset, 22, length);
    if (end == nil) return NO;
    const uint8_t *bytes = (const uint8_t *)end.bytes;
    uint16_t count = YTNextZip16(bytes + 10);
    if (YTNextZip32(bytes) != 0x06054b50 || YTNextZip32(bytes + 4) != 0 ||
        YTNextZip16(bytes + 8) != count || YTNextZip16(bytes + 20) != 0) return NO;
    uint32_t size = YTNextZip32(bytes + 12);
    uint32_t offset = YTNextZip32(bytes + 16);
    YTNextZipDirectory value = {offset, size, count};
    *directory = value;

    if (offset == UINT32_MAX || size == UINT32_MAX || count == UINT16_MAX) {
        if (endOffset < 20) return NO;
        uint64_t locatorOffset = endOffset - 20;
        NSData *locator = YTNextZipRead(input, locatorOffset, 20, endOffset);
        if (locator == nil) return NO;
        const uint8_t *record = (const uint8_t *)locator.bytes;
        uint64_t zip64Offset = YTNextZip64(record + 8);
        if (YTNextZip32(record) != 0x07064b50 || YTNextZip32(record + 4) != 0 ||
            YTNextZip32(record + 16) != 1 || locatorOffset < 56 ||
            zip64Offset != locatorOffset - 56) return NO;
        NSData *extendedEnd = YTNextZipRead(input, zip64Offset, 56, locatorOffset);
        if (extendedEnd == nil) return NO;
        const uint8_t *extended = (const uint8_t *)extendedEnd.bytes;
        if (YTNextZip32(extended) != 0x06064b50 || YTNextZip64(extended + 4) != 44 ||
            YTNextZip64(extended + 16) != 0 ||
            YTNextZip64(extended + 24) != YTNextZip64(extended + 32)) return NO;
        YTNextZipDirectory extendedValue = {YTNextZip64(extended + 48),
            YTNextZip64(extended + 40), YTNextZip64(extended + 32)};
        *directory = extendedValue;
        if ((offset != UINT32_MAX && offset != directory->offset) ||
            (size != UINT32_MAX && size != directory->length) ||
            (count != UINT16_MAX && count != directory->count)) return NO;
        endOffset = zip64Offset;
    }

    return directory->count > 0 && directory->count <= YTNextMaximumArchiveEntries &&
        directory->offset <= endOffset && directory->length == endOffset - directory->offset;
}

static inline BOOL YTNextZipReadBounds(NSData *metadata, NSUInteger nameLength,
                                       YTNextZipEntryBounds *bounds) {
    BOOL largeSize = bounds->size == UINT32_MAX;
    BOOL largeCompressed = bounds->compressed == UINT32_MAX;
    BOOL largeOffset = bounds->localOffset == UINT32_MAX;
    NSUInteger fields = largeSize + largeCompressed + largeOffset;
    if (fields == 0) return metadata.length == nameLength;
    if (metadata.length != nameLength + 4 + fields * 8) return NO;
    const uint8_t *extra = (const uint8_t *)metadata.bytes + nameLength;
    if (YTNextZip16(extra) != 1 || YTNextZip16(extra + 2) != fields * 8) return NO;
    extra += 4;
    if (largeSize) {
        bounds->size = YTNextZip64(extra);
        extra += 8;
    }
    if (largeCompressed) {
        bounds->compressed = YTNextZip64(extra);
        extra += 8;
    }
    if (largeOffset) bounds->localOffset = YTNextZip64(extra);
    return YES;
}

static inline NSString *YTNextBackupArchivePath(NSData *nameData) {
    NSString *name = [[NSString alloc] initWithData:nameData encoding:NSUTF8StringEncoding];
    if (name.length == 0) return nil;
    if ([name isEqualToString:@"SettingsBackup.plist"]) return name;
    if ([name containsString:@"\\"] || [name containsString:@":"] ||
        [name rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) {
        return nil;
    }
    NSArray<NSString *> *parts = [name componentsSeparatedByString:@"/"];
    if (parts.count < 3 || parts.count > 32 || ![parts.firstObject isEqualToString:@"Downloads"]) {
        return nil;
    }
    NSString *category = nil;
    NSUInteger categoryIndex = NSNotFound;
    for (NSUInteger index = 1; index < parts.count; index++) {
        NSString *part = parts[index];
        if (part.length == 0 || [part hasPrefix:@"."] ||
            [part lengthOfBytesUsingEncoding:NSUTF8StringEncoding] > 255) return nil;
        if (category != nil) continue;
        for (NSString *candidate in @[@"Video", @"Audio", @"Shorts"]) {
            if ([part caseInsensitiveCompare:candidate] == NSOrderedSame) {
                category = candidate;
                categoryIndex = index;
                break;
            }
        }
    }
    if (category == nil || categoryIndex + 1 >= parts.count) return nil;
    // Older exports may have placed one or more directories before the media category.
    NSMutableArray<NSString *> *target = [NSMutableArray arrayWithObjects:@"Downloads", category, nil];
    [target addObjectsFromArray:[parts subarrayWithRange:
        NSMakeRange(categoryIndex + 1, parts.count - categoryIndex - 1)]];
    return [target componentsJoinedByString:@"/"];
}

static inline BOOL YTNextZipRecordPath(NSString *path, NSMutableSet *files,
                                       NSMutableDictionary *directories) {
    NSMutableString *prefix = [NSMutableString string];
    NSArray<NSString *> *parts = [path componentsSeparatedByString:@"/"];
    for (NSUInteger index = 0; index < parts.count; index++) {
        if (index) [prefix appendString:@"/"];
        [prefix appendString:parts[index]];
        NSString *original = [prefix precomposedStringWithCanonicalMapping];
        NSString *key = [original stringByFoldingWithOptions:NSCaseInsensitiveSearch
                                                     locale:[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]];
        if ([files containsObject:key]) return NO;
        NSString *existingDirectory = directories[key];
        if (index + 1 == parts.count) {
            if (existingDirectory != nil) return NO;
            [files addObject:key];
        } else {
            if (existingDirectory != nil && ![original isEqualToString:existingDirectory]) return NO;
            directories[key] = original;
        }
    }
    return YES;
}

static inline BOOL YTNextZipRegularFile(uint32_t attributes) {
    uint32_t unixType = (attributes >> 16) & 0170000;
    return (attributes & 0x18) == 0 && (unixType == 0 || unixType == 0100000);
}

static inline NSDictionary *YTNextZipReadEntry(NSFileHandle *input, uint64_t *cursor,
                                                uint64_t centralEnd, uint64_t *localCursor,
                                                uint64_t dataEnd) {
    NSData *header = YTNextZipRead(input, *cursor, 46, centralEnd);
    if (header == nil) return nil;
    const uint8_t *central = (const uint8_t *)header.bytes;
    uint16_t flags = YTNextZip16(central + 8);
    NSUInteger nameLength = YTNextZip16(central + 28);
    NSUInteger extraLength = YTNextZip16(central + 30);
    uint32_t crc = YTNextZip32(central + 16);
    if (YTNextZip32(central) != 0x02014b50 || (flags & ~0x0800) != 0 ||
        YTNextZip16(central + 10) != 0 || nameLength == 0 || nameLength > 4096 ||
        extraLength > 28 || YTNextZip16(central + 32) != 0 ||
        YTNextZip16(central + 34) != 0 ||
        !YTNextZipRegularFile(YTNextZip32(central + 38))) return nil;
    NSData *metadata = YTNextZipRead(input, *cursor + 46, nameLength + extraLength, centralEnd);
    if (metadata == nil) return nil;
    YTNextZipEntryBounds bounds = {YTNextZip32(central + 24), YTNextZip32(central + 20),
        YTNextZip32(central + 42)};
    if (!YTNextZipReadBounds(metadata, nameLength, &bounds) ||
        bounds.size != bounds.compressed || bounds.localOffset != *localCursor) return nil;
    NSData *nameData = [metadata subdataWithRange:NSMakeRange(0, nameLength)];
    NSString *path = YTNextBackupArchivePath(nameData);
    if (path == nil || ([path isEqualToString:@"SettingsBackup.plist"] &&
        (bounds.size == 0 || bounds.size > YTNextMaximumSettingsBytes))) return nil;

    NSData *localHeader = YTNextZipRead(input, bounds.localOffset, 30, dataEnd);
    if (localHeader == nil) return nil;
    const uint8_t *local = (const uint8_t *)localHeader.bytes;
    NSUInteger localExtraLength = YTNextZip16(local + 28);
    if (YTNextZip32(local) != 0x04034b50 || YTNextZip16(local + 6) != flags ||
        YTNextZip16(local + 8) != 0 || YTNextZip32(local + 14) != crc ||
        YTNextZip16(local + 26) != nameLength || localExtraLength > 20) return nil;
    NSData *localMetadata = YTNextZipRead(input, bounds.localOffset + 30,
                                         nameLength + localExtraLength, dataEnd);
    if (localMetadata == nil) return nil;
    YTNextZipEntryBounds localBounds = {YTNextZip32(local + 22), YTNextZip32(local + 18), 0};
    if (!YTNextZipReadBounds(localMetadata, nameLength, &localBounds) ||
        localBounds.size != bounds.size || localBounds.compressed != bounds.size ||
        ![[localMetadata subdataWithRange:NSMakeRange(0, nameLength)] isEqualToData:nameData]) {
        return nil;
    }

    uint64_t payloadOffset = bounds.localOffset + 30 + nameLength + localExtraLength;
    if (bounds.size > dataEnd - payloadOffset) return nil;
    *localCursor = payloadOffset + bounds.size;
    *cursor += 46 + nameLength + extraLength;
    return @{@"path": path, @"size": @(bounds.size), @"offset": @(payloadOffset), @"crc": @(crc)};
}

static inline NSArray<NSDictionary *> *YTNextReadBackupArchive(NSFileHandle *input,
    uint64_t length, uint64_t *outputBytes, NSError **error) {
    YTNextZipDirectory directory;
    if (!YTNextZipReadDirectory(input, length, &directory)) {
        if (error) *error = YTNextInvalidArchive(@"The backup is incomplete or exceeds the archive limits.");
        return nil;
    }
    NSMutableArray *entries = [NSMutableArray arrayWithCapacity:(NSUInteger)directory.count];
    NSMutableSet *files = [NSMutableSet set];
    NSMutableDictionary *directories = [NSMutableDictionary dictionary];
    uint64_t cursor = directory.offset;
    uint64_t centralEnd = cursor + directory.length;
    uint64_t localCursor = 0;
    uint64_t total = 0;
    for (uint64_t index = 0; index < directory.count; index++) {
        @autoreleasepool {
            NSDictionary *entry = YTNextZipReadEntry(input, &cursor, centralEnd, &localCursor,
                                                     directory.offset);
            if (entry != nil && YTNextZipRecordPath(entry[@"path"], files, directories)) {
                total += [entry[@"size"] unsignedLongLongValue];
                [entries addObject:entry];
            }
        }
        if (entries.count != index + 1) {
            if (error) *error = YTNextInvalidArchive(
                @"The backup contains an invalid, unsupported, or duplicate ZIP entry.");
            return nil;
        }
    }
    if (cursor != centralEnd || localCursor != directory.offset) {
        if (error) *error = YTNextInvalidArchive(@"The backup contains unexpected ZIP data.");
        return nil;
    }
    *outputBytes = total;
    return entries;
}

static inline BOOL YTNextHasRestoreSpace(uint64_t available, uint64_t required) {
    return available >= YTNextRestoreSpaceReserve &&
        required <= available - YTNextRestoreSpaceReserve;
}


static inline BOOL YTNextCopyVerifiedPayload(NSFileHandle *input, NSFileHandle *output,
    uint64_t remaining, uint32_t expectedCRC, NSError **error) {
    uLong crc = crc32(0L, Z_NULL, 0);
    __strong NSError *failure = nil;
    while (remaining != 0) {
        @autoreleasepool {
            NSError *operationError = nil;
            NSUInteger amount = (NSUInteger)MIN(1024ULL * 1024, remaining);
            NSData *chunk = [input readDataUpToLength:amount error:&operationError];
            if (chunk.length != amount) {
                failure = operationError ?: YTNextInvalidArchive(@"The backup data is incomplete.");
                break;
            }
            if (![output writeData:chunk error:&operationError]) {
                failure = operationError ?: YTNextInvalidArchive(@"A staged file could not be written.");
                break;
            }
            crc = crc32(crc, (const Bytef *)chunk.bytes, (uInt)amount);
            remaining -= amount;
        }
    }
    if (remaining != 0 || (uint32_t)crc != expectedCRC) {
        if (error) *error = failure ?: YTNextInvalidArchive(@"A backup file failed its checksum.");
        return NO;
    }
    return YES;
}
