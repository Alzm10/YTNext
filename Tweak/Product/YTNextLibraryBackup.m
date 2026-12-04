#import "YTNextLibraryBackup.h"
#import "YTNextLibraryCatalog.h"
#import "YTNextBookmarkStore.h"
#import <CommonCrypto/CommonDigest.h>
#import <CoreFoundation/CoreFoundation.h>

const NSUInteger YTNextMaximumLibraryBackupBytes = 32 * 1024 * 1024;
static NSString *const LibraryBackupFormat = @"org.ytnext.library-backup";

static void BackupError(NSError **error, NSString *message) {
    if (error != NULL) *error = [NSError errorWithDomain:@"org.ytnext.library-backup" code:1
        userInfo:@{NSLocalizedDescriptionKey: message}];
}

static NSString *BackupDigest(NSData *data) {
    uint8_t hash[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, hash);
    NSMutableString *digest = [NSMutableString stringWithCapacity:sizeof(hash) * 2];
    for (NSUInteger index = 0; index < sizeof(hash); index++) [digest appendFormat:@"%02x", (unsigned)hash[index]];
    return digest;
}

static NSDictionary *BackupSection(NSData *data) {
    return @{@"base64": [data base64EncodedStringWithOptions:0], @"sha256": BackupDigest(data)};
}

static NSData *VerifySection(id section) {
    if (![section isKindOfClass:NSDictionary.class] || [section count] != 2 ||
        ![section[@"base64"] isKindOfClass:NSString.class] ||
        ![section[@"sha256"] isKindOfClass:NSString.class] || [section[@"sha256"] length] != 64) return nil;
    NSData *data = [[NSData alloc] initWithBase64EncodedString:section[@"base64"] options:0];
    if (data.length == 0 || ![BackupDigest(data) isEqualToString:section[@"sha256"]]) return nil;
    return data;
}

@implementation YTNextLibraryBackup

- (instancetype)initWithBookmarks:(NSData *)bookmarks count:(NSUInteger)count organization:(NSDictionary *)organization {
    self = [super init];
    if (self != nil) {
        _bookmarkData = [bookmarks copy];
        _bookmarkCount = count;
        _organization = [organization copy];
    }
    return self;
}

+ (NSData *)archiveBookmarks:(NSData *)bookmarks organization:(NSDictionary *)organization error:(NSError **)error {
    if (YTNextBookmarkBackupCount(bookmarks, error) == nil) return nil;
    NSDictionary *valid = YTNextValidateLibraryOrganization(organization);
    if (valid == nil) {
        BackupError(error, @"Library organization data is invalid.");
        return nil;
    }
    NSData *labels = [NSJSONSerialization dataWithJSONObject:valid options:NSJSONWritingSortedKeys error:error];
    if (labels == nil) return nil;
    NSDictionary *archive = @{@"format": LibraryBackupFormat, @"version": @1,
        @"bookmarks": BackupSection(bookmarks), @"organization": BackupSection(labels)};
    NSData *encoded = [NSJSONSerialization dataWithJSONObject:archive options:NSJSONWritingSortedKeys error:error];
    if (encoded.length > YTNextMaximumLibraryBackupBytes) {
        BackupError(error, @"Library backup exceeds the size limit.");
        return nil;
    }
    return encoded;
}

+ (instancetype)inspectData:(NSData *)data error:(NSError **)error {
    if (data.length == 0 || data.length > YTNextMaximumLibraryBackupBytes) {
        BackupError(error, @"Library backup has an invalid size.");
        return nil;
    }
    id root = [NSJSONSerialization JSONObjectWithData:data options:0 error:error];
    if (root == nil) return nil;
    id version = [root isKindOfClass:NSDictionary.class] ? root[@"version"] : nil;
    if (![version isEqual:@1] || CFGetTypeID((__bridge CFTypeRef)version) == CFBooleanGetTypeID() ||
        [root count] != 4 || ![root[@"format"] isEqual:LibraryBackupFormat]) {
        BackupError(error, @"Library backup format or version is unsupported.");
        return nil;
    }
    NSData *bookmarks = VerifySection(root[@"bookmarks"]);
    NSData *organization = VerifySection(root[@"organization"]);
    if (bookmarks == nil || organization == nil) {
        BackupError(error, @"Library backup failed its integrity check.");
        return nil;
    }
    NSNumber *count = YTNextBookmarkBackupCount(bookmarks, error);
    if (count == nil) return nil;
    id decoded = [NSJSONSerialization JSONObjectWithData:organization options:0 error:error];
    NSDictionary *valid = YTNextValidateLibraryOrganization(decoded);
    if (valid == nil) {
        BackupError(error, @"Library organization data is invalid.");
        return nil;
    }
    return [[self alloc] initWithBookmarks:bookmarks count:count.unsignedIntegerValue organization:valid];
}

@end
