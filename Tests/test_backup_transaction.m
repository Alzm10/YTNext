#import "../Tweak/Features/Downloads/BackupRestoreTransaction.h"
#import <CoreFoundation/CoreFoundation.h>

#include <assert.h>
#include <stdio.h>
#include <sys/stat.h>

static NSString *const OwnedKey = @"YTKACE.Preference.Fixture";
static NSString *const RemovedKey = @"YTKACE.Preference.OldFixture";
static NSString *const HostKey = @"fixture-host-preference";

static NSURL *child(NSURL *parent, NSString *name) {
    return [parent URLByAppendingPathComponent:name];
}

static void makeFolder(NSURL *URL) {
    assert([NSFileManager.defaultManager createDirectoryAtURL:URL withIntermediateDirectories:YES
        attributes:nil error:nil]);
}

static void writeText(NSURL *URL, NSString *text) {
    makeFolder(URL.URLByDeletingLastPathComponent);
    assert([text writeToURL:URL atomically:YES encoding:NSUTF8StringEncoding error:nil]);
}

static NSString *readText(NSURL *URL) {
    return [NSString stringWithContentsOfURL:URL encoding:NSUTF8StringEncoding error:nil];
}

static void storeSettings(NSString *domain, NSDictionary *settings) {
    CFStringRef name = (__bridge CFStringRef)domain;
    CFPreferencesSetMultiple((__bridge CFDictionaryRef)settings, NULL, name,
        kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    assert(CFPreferencesSynchronize(name, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
}

static NSDictionary *readSettings(NSString *domain) {
    return CFBridgingRelease(CFPreferencesCopyMultiple(NULL, (__bridge CFStringRef)domain,
        kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
}

static void testSuccessfulRestore(NSURL *workspace, NSURL *live, NSString *domain) {
    NSURL *settings = child(workspace, @"Incoming/SettingsBackup.plist");
    makeFolder(settings.URLByDeletingLastPathComponent);
    assert([@{OwnedKey: @2} writeToURL:settings error:nil]);
    writeText(child(live, @"Video/Original.mp4"), @"original");
    writeText(child(workspace, @"Incoming/Downloads/Video/Original.mp4"), @"original");
    writeText(child(workspace, @"Incoming/Downloads/Video/Imported.mp4"), @"imported");
    storeSettings(domain, @{OwnedKey: @1, RemovedKey: @YES, HostKey: @"host"});
    NSError *error = nil;
    assert(YTNextQueueRestore(workspace, YES, YES, &error));
    assert(!YTNextQueueRestore(workspace, YES, YES, &error));
    assert(error != nil);
    error = nil;
    NSString *notice = nil;
    assert(YTNextFinishPendingRestore(workspace, live, domain, NO, &notice, &error));
    assert(YTNextRestoreIsPending(workspace) && notice == nil && error == nil);
    assert([readSettings(domain)[OwnedKey] isEqual:@1]);
    BOOL committed = YTNextFinishPendingRestore(workspace, live, domain, YES, &notice, &error);
    if (!committed) fprintf(stderr, "Owned restore fixture: %s (%s %ld)\n", error.localizedDescription.UTF8String,
        error.domain.UTF8String, (long)error.code);
    assert(committed);
    assert(notice != nil && error == nil && !YTNextRestoreIsPending(workspace));
    assert([readText(child(live, @"Video/Original.mp4")) isEqual:@"original"]);
    assert([readText(child(live, @"Video/Imported.mp4")) isEqual:@"imported"]);
    assert(([readSettings(domain) isEqual:@{OwnedKey: @2, HostKey: @"host"}]));
}

static void testConflict(NSURL *workspace, NSURL *live, NSString *domain) {
    writeText(child(workspace, @"Incoming/Downloads/Video/Original.mp4"), @"different");
    NSURL *settings = child(workspace, @"Incoming/SettingsBackup.plist");
    assert([@{OwnedKey: @3} writeToURL:settings error:nil]);
    NSError *error = nil;
    assert(YTNextQueueRestore(workspace, YES, YES, &error));
    assert(!YTNextFinishPendingRestore(workspace, live, domain, YES, NULL, &error));
    assert(error != nil && !YTNextRestoreIsPending(workspace));
    assert([readText(child(live, @"Video/Original.mp4")) isEqual:@"original"]);
    assert([readSettings(domain)[OwnedKey] isEqual:@2]);
    assert([readSettings(domain)[HostKey] isEqual:@"host"]);
}

static void testInterruptedSwap(NSURL *workspace, NSURL *live, NSString *domain) {
    NSURL *candidate = child(workspace, @"Candidate");
    writeText(child(candidate, @"Audio/Staged.m4a"), @"staged");
    struct stat old, new;
    assert(lstat(live.fileSystemRepresentation, &old) == 0);
    assert(lstat(candidate.fileSystemRepresentation, &new) == 0);
    // Model termination after an atomic swap and preference write, before the commit marker.
    NSDictionary *journal = @{@"schema": @1, @"phase": @"applying", @"settings": @YES,
        @"media": @YES, @"oldSettings": @{OwnedKey: @2}, @"oldLibrary": @(old.st_ino),
        @"newLibrary": @(new.st_ino)};
    assert([journal writeToURL:child(workspace, @"transaction.plist") error:nil]);
    assert(renamex_np(live.fileSystemRepresentation, candidate.fileSystemRepresentation, RENAME_SWAP) == 0);
    storeSettings(domain, @{OwnedKey: @3});
    assert([readText(child(live, @"Audio/Staged.m4a")) isEqual:@"staged"]);
    NSError *error = nil;
    NSString *notice = nil;
    assert(YTNextFinishPendingRestore(workspace, live, domain, NO, &notice, &error));
    assert(error == nil && notice != nil && !YTNextRestoreIsPending(workspace));
    assert([readSettings(domain)[OwnedKey] isEqual:@2]);
    assert([readSettings(domain)[HostKey] isEqual:@"host"]);
    assert(readText(child(live, @"Audio/Staged.m4a")) == nil);
    assert([readText(child(live, @"Video/Original.mp4")) isEqual:@"original"]);
}

static void testFileFailure(NSURL *workspace, NSURL *live, NSString *domain) {
    writeText(child(live, @"Blocked"), @"existing file");
    writeText(child(workspace, @"Incoming/Downloads/Blocked/item.mp4"), @"staged");
    NSError *error = nil;
    assert(YTNextQueueRestore(workspace, NO, YES, &error));
    assert(!YTNextFinishPendingRestore(workspace, live, domain, YES, NULL, &error));
    assert(error != nil && !YTNextRestoreIsPending(workspace));
    assert([readText(child(live, @"Blocked")) isEqual:@"existing file"]);
    assert([readText(child(live, @"Video/Original.mp4")) isEqual:@"original"]);
}

int main(void) {
    @autoreleasepool {
        NSString *identifier = NSUUID.UUID.UUIDString;
        NSURL *root = child([NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES], identifier);
        NSURL *workspace = child(root, @"Restore");
        NSURL *live = child(root, @"Library");
        NSString *domain = [@"com.ytnext.restore-fixture." stringByAppendingString:identifier];
        testSuccessfulRestore(workspace, live, domain);
        testConflict(workspace, live, domain);
        testInterruptedSwap(workspace, live, domain);
        testFileFailure(workspace, live, domain);
        CFStringRef name = (__bridge CFStringRef)domain;
        CFPreferencesSetMultiple(NULL, (__bridge CFArrayRef)readSettings(domain).allKeys,
            name, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        assert(CFPreferencesSynchronize(name, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
        assert([NSFileManager.defaultManager removeItemAtURL:root error:nil]);
        puts("Backup transaction fixtures passed");
    }
}
