#import "../Tweak/Features/Downloads/BackupSettingsValidation.h"
#import "../Tweak/Features/Downloads/BackupArchiveValidation.h"

#include <assert.h>
#include <stdio.h>

static void writeNumber(NSMutableData *data, uint64_t value, NSUInteger size) {
    for (NSUInteger index = 0; index < size; index++) {
        uint8_t byte = (uint8_t)(value >> (index * 8));
        [data appendBytes:&byte length:1];
    }
}

static NSMutableData *makeArchive(NSArray<NSString *> *paths, uint32_t attributes) {
    NSMutableData *archive = [NSMutableData data];
    NSMutableData *directory = [NSMutableData data];
    for (NSString *path in paths) {
        NSData *name = [path dataUsingEncoding:NSUTF8StringEncoding];
        uint32_t fileOffset = (uint32_t)archive.length;
        writeNumber(archive, 0x04034b50, 4);
        writeNumber(archive, 20, 2);
        writeNumber(archive, 0x0800, 2);
        writeNumber(archive, 0, 2); // Stored
        writeNumber(archive, 0, 4); // Timestamp
        writeNumber(archive, 0x8cdc1683, 4); // CRC32 of "x"
        writeNumber(archive, 1, 4);
        writeNumber(archive, 1, 4);
        writeNumber(archive, name.length, 2);
        writeNumber(archive, 0, 2);
        [archive appendData:name];
        [archive appendBytes:"x" length:1];

        writeNumber(directory, 0x02014b50, 4);
        writeNumber(directory, 0x0314, 2); // Unix origin
        writeNumber(directory, 20, 2);
        writeNumber(directory, 0x0800, 2);
        writeNumber(directory, 0, 2);
        writeNumber(directory, 0, 4);
        writeNumber(directory, 0x8cdc1683, 4);
        writeNumber(directory, 1, 4);
        writeNumber(directory, 1, 4);
        writeNumber(directory, name.length, 2);
        writeNumber(directory, 0, 8); // Extra, comment, disk, and internal attributes
        writeNumber(directory, attributes, 4);
        writeNumber(directory, fileOffset, 4);
        [directory appendData:name];
    }
    uint64_t directoryOffset = archive.length;
    [archive appendData:directory];
    writeNumber(archive, 0x06054b50, 4);
    writeNumber(archive, 0, 4);
    writeNumber(archive, paths.count, 2);
    writeNumber(archive, paths.count, 2);
    writeNumber(archive, directory.length, 4);
    writeNumber(archive, directoryOffset, 4);
    writeNumber(archive, 0, 2);
    return archive;
}

static NSArray<NSDictionary *> *readArchive(NSData *contents, uint64_t *bytes) {
    NSURL *URL = [[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES]
        URLByAppendingPathComponent:NSUUID.UUID.UUIDString];
    assert([contents writeToURL:URL options:NSDataWritingAtomic error:nil]);
    NSFileHandle *file = [NSFileHandle fileHandleForReadingFromURL:URL error:nil];
    assert(file != nil);
    NSError *error = nil;
    NSArray *result = YTNextReadBackupArchive(file, contents.length, bytes, &error);
    assert((result != nil) == (error == nil));
    assert([file closeAndReturnError:nil]);
    assert([NSFileManager.defaultManager removeItemAtURL:URL error:nil]);
    return result;
}

static void testPayload(NSData *archive, NSDictionary *entry, BOOL writeable,
                         BOOL expectedResult) {
    NSURL *folder = [[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES]
        URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
    NSFileManager *files = NSFileManager.defaultManager;
    assert([files createDirectoryAtURL:folder withIntermediateDirectories:NO attributes:nil error:nil]);
    NSURL *source = [folder URLByAppendingPathComponent:@"archive"];
    NSURL *destination = [folder URLByAppendingPathComponent:@"staged"];
    assert([archive writeToURL:source options:NSDataWritingAtomic error:nil]);
    assert([NSData.data writeToURL:destination options:NSDataWritingAtomic error:nil]);
    NSFileHandle *input = [NSFileHandle fileHandleForReadingFromURL:source error:nil];
    NSFileHandle *output = writeable ? [NSFileHandle fileHandleForWritingToURL:destination error:nil] :
        [NSFileHandle fileHandleForReadingFromURL:destination error:nil];
    assert(input != nil && output != nil);
    assert([input seekToOffset:[entry[@"offset"] unsignedLongLongValue] error:nil]);
    NSError *error = nil;
    assert(YTNextCopyVerifiedPayload(input, output, [entry[@"size"] unsignedLongLongValue],
        [entry[@"crc"] unsignedIntValue], &error) == expectedResult);
    assert((error == nil) == expectedResult);
    assert([input closeAndReturnError:nil] && [output closeAndReturnError:nil]);
    if (expectedResult) assert([[NSData dataWithContentsOfURL:destination] isEqual:[@"x" dataUsingEncoding:NSUTF8StringEncoding]]);
    assert([files removeItemAtURL:folder error:nil]);
}

static void testArchives(void) {
    uint64_t bytes = 0;
    NSMutableData *good = makeArchive(@[@"SettingsBackup.plist",
        @"Downloads/legacy/video/Clip.mp4", @"Downloads/Video/Clip.jpg"], 0);
    NSArray *result = readArchive(good, &bytes);
    assert(result.count == 3 && bytes == 3);
    assert([result[1][@"path"] isEqual:@"Downloads/Video/Clip.mp4"]);
    assert([result[1][@"crc"] unsignedIntValue] == 0x8cdc1683);
    testPayload(good, result[1], YES, YES);
    testPayload(good, result[1], NO, NO);
    NSMutableData *damaged = [good mutableCopy];
    ((uint8_t *)damaged.mutableBytes)[[result[1][@"offset"] unsignedIntegerValue]] ^= 1;
    assert(readArchive(damaged, &bytes).count == 3);
    testPayload(damaged, result[1], YES, NO);

    assert(readArchive(makeArchive(@[@"Downloads/Audio/Clip.m4a"], 0100644u << 16), &bytes).count == 1);
    assert(readArchive(makeArchive(@[], 0), &bytes) == nil);
    assert(readArchive(makeArchive(@[@"Downloads/Audio/Clip.m4a"], 0120777u << 16), &bytes) == nil);
    assert(readArchive(makeArchive(@[@"Downloads/Audio/Clip.m4a"], 0x10), &bytes) == nil);
    assert(readArchive(makeArchive(@[@"Downloads/Video/Clip.mp4",
        @"Downloads/legacy/video/clip.MP4"], 0), &bytes) == nil);
    assert(readArchive(makeArchive(@[@"Downloads/Video/Clip.mp4",
        @"Downloads/Video/Clip.mp4"], 0), &bytes) == nil);
    assert(readArchive(makeArchive(@[@"Downloads/Video/Clip.mp4",
        @"Downloads/Video/Clip.mp4/sidecar"], 0), &bytes) == nil);
    assert(readArchive(makeArchive(@[@"Downloads/Video/Caf\u00E9.mp4",
        @"Downloads/Video/Cafe\u0301.mp4"], 0), &bytes) == nil);
    for (NSString *path in @[@"../SettingsBackup.plist", @"/Downloads/Video/Clip.mp4",
        @"Downloads/Video/../Clip.mp4", @"Downloads/Video//Clip.mp4",
        @"Downloads/Other/Clip.mp4", @"Downloads/Video/folder\\Clip.mp4"]) {
        assert(readArchive(makeArchive(@[path], 0), &bytes) == nil);
    }

    NSMutableData *malformed = [good mutableCopy];
    ((uint8_t *)malformed.mutableBytes)[14] ^= 1; // Local and central CRC disagree.
    assert(readArchive(malformed, &bytes) == nil);
    malformed = [good mutableCopy];
    ((uint8_t *)malformed.mutableBytes)[8] = 8; // Unsupported compression.
    assert(readArchive(malformed, &bytes) == nil);
    assert(readArchive([good subdataWithRange:NSMakeRange(0, good.length - 22)], &bytes) == nil);
    assert(!YTNextHasRestoreSpace(YTNextRestoreSpaceReserve - 1, 0));
    assert(!YTNextHasRestoreSpace(YTNextRestoreSpaceReserve + 5, 6));
    assert(YTNextHasRestoreSpace(YTNextRestoreSpaceReserve + 5, 5));
}

int main(void) {
    @autoreleasepool {
        assert(YTNextBackupSettingsAreValid(@{}));
        assert(YTNextBackupSettingsAreValid(@{
            @"YTKACE.Preference.Gestures.Enabled": @YES,
            @"YTKACE.Preference.Tabs.Order": @[@"home", @"ytkace"]
        }));
        assert(!YTNextBackupSettingsAreValid(@{
            @"YTKACE.Preference.Gestures.Enabled": @YES,
            @"AppleLanguages": @[@"en"]
        }));
        assert(!YTNextBackupSettingsAreValid(@{@"YTKACE.Preference.": @YES}));
        assert(!YTNextBackupSettingsAreValid(@{@42: @YES}));
        assert(!YTNextBackupSettingsAreValid(@{@"YTNext.Launch.SafeMode": @YES}));
        assert(!YTNextBackupSettingsAreValid(@{@"YTKACE.Preference.Gestures.Enabled": [NSObject new]}));
        assert(!YTNextBackupSettingsAreValid(@[]));
        assert(!YTNextBackupSettingsAreValid(nil));
        testArchives();
        puts("Backup settings, ZIP metadata and payload fixtures passed");
    }
    return 0;
}
