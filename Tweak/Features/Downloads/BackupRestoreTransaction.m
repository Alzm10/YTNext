#import "BackupRestoreTransaction.h"
#import "BackupArchiveValidation.h"
#import "BackupSettingsValidation.h"
#import <CoreFoundation/CoreFoundation.h>
#import <TargetConditionals.h>

#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>

static NSString *const YTNextJournal = @"transaction.plist";
static NSString *const YTNextIncoming = @"Incoming";
static NSString *const YTNextCandidate = @"Candidate";
static const uint64_t YTNextMaximumJournalBytes = 16ULL * 1024 * 1024;

static BOOL YTNextRestoreFailure(NSError **error, NSString *message) {
    if (error) *error = [NSError errorWithDomain:@"YTNextRestore" code:1
        userInfo:@{NSLocalizedDescriptionKey: message}];
    return NO;
}

static NSURL *YTNextJournalURL(NSURL *workspace) {
    return [workspace URLByAppendingPathComponent:YTNextJournal isDirectory:NO];
}

NSURL *YTNextRestoreWorkspace(void) {
    NSURL *root = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory
                                                       inDomains:NSUserDomainMask].firstObject;
    return [[root URLByAppendingPathComponent:@"YTNext" isDirectory:YES]
        URLByAppendingPathComponent:@"Restore" isDirectory:YES];
}

static BOOL YTNextRestoreItem(NSURL *URL, mode_t kind, struct stat *info, NSError **error) {
    if (lstat(URL.fileSystemRepresentation, info) == 0) {
        if ((info->st_mode & S_IFMT) == kind) return YES;
        return YTNextRestoreFailure(error, @"Restore encountered an unexpected file type.");
    }
    if (errno != ENOENT) return YTNextRestoreFailure(error, @"Restore could not access local storage.");
    memset(info, 0, sizeof(*info));
    return YES;
}

BOOL YTNextRestoreIsPending(NSURL *workspace) {
    struct stat info;
    return lstat(YTNextJournalURL(workspace).fileSystemRepresentation, &info) == 0 || errno != ENOENT;
}

static BOOL YTNextWriteJournal(NSURL *workspace, NSDictionary *value, NSError **error) {
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:value
        format:NSPropertyListBinaryFormat_v1_0 options:0 error:error];
    if (data == nil) return NO;
    if (data.length > YTNextMaximumJournalBytes) {
        return YTNextRestoreFailure(error, @"There are too many stored settings to save a rollback snapshot.");
    }
    NSDataWritingOptions options = NSDataWritingAtomic;
#if TARGET_OS_IPHONE
    options |= NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication;
#endif
    return [data writeToURL:YTNextJournalURL(workspace) options:options error:error];
}

BOOL YTNextQueueRestore(NSURL *workspace, BOOL hasSettings, BOOL hasMedia, NSError **error) {
    if (!hasSettings && !hasMedia) return YTNextRestoreFailure(error, @"The backup is empty.");
    if (YTNextRestoreIsPending(workspace)) {
        return YTNextRestoreFailure(error, @"A restore is already scheduled. Reopen the app to finish it.");
    }
    return YTNextWriteJournal(workspace, @{@"schema": @1, @"phase": @"queued",
            @"settings": @(hasSettings), @"media": @(hasMedia)}, error);
}

static NSDictionary *YTNextReadJournal(NSURL *workspace, NSError **error) {
    struct stat info, parent;
    NSURL *URL = YTNextJournalURL(workspace);
    if (!YTNextRestoreItem(workspace, S_IFDIR, &parent, error) ||
        !YTNextRestoreItem(URL, S_IFREG, &info, error)) return nil;
    if (parent.st_ino == 0 || info.st_ino == 0 || info.st_size <= 0 ||
        (uint64_t)info.st_size > YTNextMaximumJournalBytes) {
        YTNextRestoreFailure(error, @"The restore journal is missing or damaged.");
        return nil;
    }
    NSDictionary *journal = [NSDictionary dictionaryWithContentsOfURL:URL error:error];
    if (journal == nil) return nil;
    if (![journal[@"schema"] isEqual:@1] || ![journal[@"phase"] isKindOfClass:NSString.class] ||
        CFGetTypeID((__bridge CFTypeRef)(journal[@"settings"] ?: NSNull.null)) != CFBooleanGetTypeID() ||
        CFGetTypeID((__bridge CFTypeRef)(journal[@"media"] ?: NSNull.null)) != CFBooleanGetTypeID() ||
        (![journal[@"settings"] boolValue] && ![journal[@"media"] boolValue])) {
        YTNextRestoreFailure(error, @"The restore journal has invalid metadata.");
        return nil;
    }
    return journal;
}

static NSDictionary *YTNextStoredSettings(NSString *domain) {
    NSDictionary *all = CFBridgingRelease(CFPreferencesCopyMultiple(NULL,
        (__bridge CFStringRef)domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    NSMutableDictionary *settings = [NSMutableDictionary dictionary];
    [all enumerateKeysAndObjectsUsingBlock:^(id key, id value, BOOL *stop) {
        (void)stop;
        if (YTNextBackupOwnsPreferenceKey(key)) settings[key] = value;
    }];
    return settings;
}

static BOOL YTNextApplySettings(NSString *domain, NSDictionary *settings, NSError **error) {
    NSMutableSet *remove = [NSMutableSet setWithArray:YTNextStoredSettings(domain).allKeys];
    [remove minusSet:[NSSet setWithArray:settings.allKeys]];
    CFStringRef app = (__bridge CFStringRef)domain;
    CFPreferencesSetMultiple((__bridge CFDictionaryRef)settings,
        (__bridge CFArrayRef)remove.allObjects, app, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (!CFPreferencesSynchronize(app, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) ||
        ![YTNextStoredSettings(domain) isEqualToDictionary:settings]) {
        return YTNextRestoreFailure(error, @"Restored settings could not be saved and verified.");
    }
    return YES;
}

static BOOL YTNextLibraryContainsOnlyFilesAndDirectories(NSURL *library, NSError **error) {
    struct stat root;
    if (!YTNextRestoreItem(library, S_IFDIR, &root, error)) return NO;
    if (root.st_ino == 0) return YTNextRestoreFailure(error, @"A required library folder is missing.");
    __block NSError *walkError = nil;
    NSDirectoryEnumerator<NSURL *> *items = [NSFileManager.defaultManager enumeratorAtURL:library
        includingPropertiesForKeys:nil options:0 errorHandler:^BOOL(NSURL *URL, NSError *failure) {
            (void)URL;
            walkError = failure;
            return NO;
        }];
    for (NSURL *URL in items) {
        struct stat info;
        if (lstat(URL.fileSystemRepresentation, &info) != 0 ||
            (!S_ISREG(info.st_mode) && !S_ISDIR(info.st_mode))) {
            return YTNextRestoreFailure(error, @"The existing library contains an unsupported or changed item.");
        }
    }
    if (walkError || items == nil) {
        return YTNextRestoreFailure(error, @"The existing library could not be read.");
    }
    return YES;
}

static BOOL YTNextMergeMedia(NSURL *incoming, NSURL *candidate, NSError **error) {
    NSFileManager *files = NSFileManager.defaultManager;
    NSURL *source = [incoming URLByAppendingPathComponent:@"Downloads" isDirectory:YES];
    if (!YTNextLibraryContainsOnlyFilesAndDirectories(source, error)) return NO;
    __block NSError *walkError = nil;
    NSDirectoryEnumerator<NSURL *> *items = [files enumeratorAtURL:source
        includingPropertiesForKeys:@[NSURLIsDirectoryKey] options:0
        errorHandler:^BOOL(NSURL *URL, NSError *failure) {
            (void)URL;
            walkError = failure;
            return NO;
        }];
    NSString *rootPath = source.URLByResolvingSymlinksInPath.URLByStandardizingPath.path;
    NSString *prefix = [rootPath stringByAppendingString:@"/"];
    for (NSURL *file in items) {
        NSNumber *directory = nil;
        if (![file getResourceValue:&directory forKey:NSURLIsDirectoryKey error:error]) return NO;
        NSString *filePath = file.URLByResolvingSymlinksInPath.URLByStandardizingPath.path;
        if (![filePath hasPrefix:prefix]) return YTNextRestoreFailure(error, @"A staged media path changed.");
        NSString *relative = [filePath substringFromIndex:prefix.length];
        NSURL *target = [candidate URLByAppendingPathComponent:relative isDirectory:directory.boolValue];
        struct stat info;
        if (!YTNextRestoreItem(target, directory.boolValue ? S_IFDIR : S_IFREG, &info, error)) return NO;
        if (directory.boolValue) {
            if (info.st_ino == 0 &&
                ![files createDirectoryAtURL:target withIntermediateDirectories:NO attributes:nil error:error]) return NO;
        } else if (info.st_ino == 0) {
            if (![files copyItemAtURL:file toURL:target error:error]) return NO;
        } else if (![files contentsEqualAtPath:file.path andPath:target.path]) {
            return YTNextRestoreFailure(error,
                @"A restored file has the same name as different media in your library. Rename the existing item and try again.");
        }
    }
    if (walkError || items == nil) return YTNextRestoreFailure(error, @"Staged media could not be read.");
    return YES;
}

static BOOL YTNextPrepareLibrary(NSURL *library, NSURL *incoming, NSURL *candidate,
                                 NSMutableDictionary *journal, NSError **error) {
    NSFileManager *files = NSFileManager.defaultManager;
    struct stat live, staged;
    if (!YTNextRestoreItem(library, S_IFDIR, &live, error) ||
        !YTNextRestoreItem(candidate, S_IFDIR, &staged, error)) return NO;
    if (staged.st_ino != 0 && ![files removeItemAtURL:candidate error:error]) return NO;

    if (live.st_ino != 0) {
        if (!YTNextLibraryContainsOnlyFilesAndDirectories(library, error) ||
            ![files copyItemAtURL:library toURL:candidate error:error] ||
            !YTNextLibraryContainsOnlyFilesAndDirectories(candidate, error)) return NO;
    } else if (![files createDirectoryAtURL:candidate withIntermediateDirectories:NO
                                 attributes:nil error:error]) {
        return NO;
    }
    if (!YTNextMergeMedia(incoming, candidate, error) ||
        !YTNextRestoreItem(candidate, S_IFDIR, &staged, error)) return NO;
    NSURL *parent = library.URLByDeletingLastPathComponent;
    struct stat parentInfo;
    if (!YTNextRestoreItem(parent, S_IFDIR, &parentInfo, error)) return NO;
    if (parentInfo.st_ino == 0 && ![files createDirectoryAtURL:parent
        withIntermediateDirectories:YES attributes:nil error:error]) return NO;
    if (staged.st_ino == 0 || (live.st_ino != 0 && staged.st_dev != live.st_dev)) {
        return YTNextRestoreFailure(error, @"The library and restore workspace must use the same storage volume.");
    }
    journal[@"oldLibrary"] = @(live.st_ino);
    journal[@"newLibrary"] = @(staged.st_ino);
    return YES;
}

static BOOL YTNextSetLibraryState(NSURL *library, NSURL *candidate, NSDictionary *journal,
                                  BOOL installing, NSError **error) {
    NSNumber *old = journal[@"oldLibrary"], *new = journal[@"newLibrary"];
    if (![old isKindOfClass:NSNumber.class] || ![new isKindOfClass:NSNumber.class] ||
        old.unsignedLongLongValue == new.unsignedLongLongValue || new.unsignedLongLongValue == 0) {
        return YTNextRestoreFailure(error, @"The restore journal has invalid library information.");
    }
    ino_t original = old.unsignedLongLongValue;
    ino_t replacement = new.unsignedLongLongValue;
    struct stat live, staged;
    if (!YTNextRestoreItem(library, S_IFDIR, &live, error) ||
        !YTNextRestoreItem(candidate, S_IFDIR, &staged, error)) return NO;
    if (live.st_ino != 0 && staged.st_ino != 0 && live.st_dev != staged.st_dev) {
        return YTNextRestoreFailure(error, @"The library and restore workspace use different storage volumes.");
    }
    BOOL before = live.st_ino == original && staged.st_ino == replacement;
    BOOL after = live.st_ino == replacement && staged.st_ino == original;
    if (!before && !after) return YTNextRestoreFailure(error, @"The library changed during restoration.");
    if ((installing && after) || (!installing && before)) return YES;

    NSURL *from = installing ? candidate : library;
    NSURL *to = installing ? library : candidate;
    unsigned int flags = original == 0 ? RENAME_EXCL : RENAME_SWAP;
    if (renamex_np(from.fileSystemRepresentation, to.fileSystemRepresentation, flags) != 0) {
        int code = errno;
        if (error) *error = [NSError errorWithDomain:NSPOSIXErrorDomain code:code
            userInfo:@{NSLocalizedDescriptionKey: @"The library folders could not be exchanged safely."}];
        return NO;
    }
    return YES;
}

static BOOL YTNextRollback(NSURL *library, NSURL *candidate, NSDictionary *journal,
                           NSString *domain, NSError **error) {
    if ([journal[@"media"] boolValue] &&
        !YTNextSetLibraryState(library, candidate, journal, NO, error)) return NO;
    if ([journal[@"settings"] boolValue]) {
        NSDictionary *original = journal[@"oldSettings"];
        if (domain.length == 0 || !YTNextBackupSettingsAreValid(original)) {
            return YTNextRestoreFailure(error, @"The original settings snapshot is unavailable.");
        }
        if (!YTNextApplySettings(domain, original, error)) return NO;
    }
    return YES;
}

static BOOL YTNextCloseJournal(NSURL *workspace, NSDictionary *journal, NSString *phase,
                               NSError **error) {
    NSMutableDictionary *result = [journal mutableCopy];
    result[@"phase"] = phase;
    if (!YTNextWriteJournal(workspace, result, error)) return NO;
    // The committed or rolled-back marker is authoritative if cleanup is interrupted.
    [NSFileManager.defaultManager removeItemAtURL:workspace error:nil];
    return YES;
}

BOOL YTNextFinishPendingRestore(NSURL *workspace, NSURL *library, NSString *domain,
    BOOL allowQueuedRestore, NSString **notice, NSError **error) {
    if (!YTNextRestoreIsPending(workspace)) return YES;
    NSMutableDictionary *journal = [YTNextReadJournal(workspace, error) mutableCopy];
    if (journal == nil) return NO;

    NSURL *incoming = [workspace URLByAppendingPathComponent:YTNextIncoming isDirectory:YES];
    NSURL *candidate = [workspace URLByAppendingPathComponent:YTNextCandidate isDirectory:YES];
    NSString *phase = journal[@"phase"];
    if ([phase isEqual:@"committed"] || [phase isEqual:@"rolled-back"]) {
        [NSFileManager.defaultManager removeItemAtURL:workspace error:nil];
        return YES;
    }
    if ([phase isEqual:@"applying"]) {
        if (!YTNextRollback(library, candidate, journal, domain, error) ||
            !YTNextCloseJournal(workspace, journal, @"rolled-back", error)) return NO;
        if (notice) *notice = @"An interrupted restore was rolled back. Your original library and settings were recovered.";
        return YES;
    }
    if (![phase isEqual:@"queued"]) return YTNextRestoreFailure(error, @"The restore journal has an unknown state.");
    if (!allowQueuedRestore) return YES;

    BOOL settings = [journal[@"settings"] boolValue];
    BOOL media = [journal[@"media"] boolValue];
    NSDictionary *desired = nil;
    NSError *failure = nil;
    if (settings) {
        NSURL *URL = [incoming URLByAppendingPathComponent:@"SettingsBackup.plist" isDirectory:NO];
        struct stat info;
        if (!YTNextRestoreItem(URL, S_IFREG, &info, &failure) || info.st_ino == 0 ||
            info.st_size <= 0 || (uint64_t)info.st_size > YTNextMaximumSettingsBytes) {
            return YTNextCloseJournal(workspace, journal, @"rolled-back", error) &&
                YTNextRestoreFailure(error, @"The staged settings could not be read. Your data was preserved.");
        }
        desired = [NSDictionary dictionaryWithContentsOfURL:URL error:&failure];
        if (domain.length == 0 || !YTNextBackupSettingsAreValid(desired)) {
            return YTNextCloseJournal(workspace, journal, @"rolled-back", error) &&
                YTNextRestoreFailure(error, @"The staged settings were invalid. Your data was preserved.");
        }
        journal[@"oldSettings"] = YTNextStoredSettings(domain);
    }
    if (media && !YTNextPrepareLibrary(library, incoming, candidate, journal, &failure)) {
        return YTNextCloseJournal(workspace, journal, @"rolled-back", error) &&
            YTNextRestoreFailure(error, failure.localizedDescription ?: @"Your library could not be staged.");
    }
    journal[@"phase"] = @"applying";
    if (!YTNextWriteJournal(workspace, journal, &failure)) {
        [journal removeObjectForKey:@"oldSettings"];
        return YTNextCloseJournal(workspace, journal, @"rolled-back", error) &&
            YTNextRestoreFailure(error, failure.localizedDescription ?: @"The rollback snapshot could not be saved.");
    }

    BOOL swapped = !media || YTNextSetLibraryState(library, candidate, journal, YES, &failure);
    BOOL applied = swapped && (!settings || YTNextApplySettings(domain, desired, &failure));
    if (applied && YTNextCloseJournal(workspace, journal, @"committed", &failure)) {
        if (notice) *notice = @"Backup restoration finished.";
        return YES;
    }
    if (!YTNextRollback(library, candidate, journal, domain, error) ||
        !YTNextCloseJournal(workspace, journal, @"rolled-back", error)) return NO;
    return YTNextRestoreFailure(error, failure.localizedDescription ?: @"Restoration was rolled back.");
}
