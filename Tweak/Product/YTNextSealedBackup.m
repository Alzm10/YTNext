#import "YTNextSealedBackup.h"
#import <CommonCrypto/CommonCryptor.h>
#import <CommonCrypto/CommonDigest.h>
#import <CommonCrypto/CommonHMAC.h>
#import <CommonCrypto/CommonKeyDerivation.h>
#import <Security/Security.h>
#include <string.h>

// Version 1 uses PBKDF2-HMAC-SHA256 and RFC 7518 A256CBC-HS512.
// The magic, version and salt are authenticated as associated data.
enum {
    SaltLength = 16,
    HeaderLength = 8 + SaltLength,
    IVLength = kCCBlockSizeAES128,
    TagLength = 32,
    KeyLength = 2 * kCCKeySizeAES256,
    Iterations = 600000
};
static const uint8_t Magic[] = {'Y', 'T', 'N', 'L', 'B', 'K', 'P'};
static const uint8_t Version = 1;
const NSUInteger YTNextSealedBackupOverhead = HeaderLength + IVLength + kCCBlockSizeAES128 + TagLength;

BOOL YTNextIsSealedBackup(NSData *document) {
    return document.length >= sizeof(Magic) && memcmp(document.bytes, Magic, sizeof(Magic)) == 0;
}

BOOL YTNextBackupPasswordIsValid(NSString *password) {
    if (password.length < 12 || password.length > 1024) return NO;
    NSUInteger bytes = [password lengthOfBytesUsingEncoding:NSUTF8StringEncoding];
    return bytes >= 12 && bytes <= 1024;
}

static BOOL DeriveKeys(NSString *password, const uint8_t *salt, uint8_t *keys) {
    if (!YTNextBackupPasswordIsValid(password)) return NO;
    NSData *bytes = [password dataUsingEncoding:NSUTF8StringEncoding];
    return bytes != nil && CCKeyDerivationPBKDF(kCCPBKDF2, bytes.bytes, bytes.length, salt, SaltLength,
        kCCPRFHmacAlgSHA256, Iterations, keys, KeyLength) == kCCSuccess;
}

static void Erase(void *buffer, size_t length) {
    volatile uint8_t *bytes = buffer;
    for (size_t index = 0; index < length; index++) bytes[index] = 0;
}

static void ComputeTag(const uint8_t *key, const uint8_t *envelope, size_t ciphertextLength, uint8_t *tag) {
    CCHmacContext mac;
    uint8_t digest[CC_SHA512_DIGEST_LENGTH];
    // RFC 7518 AL is the big-endian 64-bit bit length of the associated data.
    const uint8_t associatedLength[] = {0, 0, 0, 0, 0, 0, 0, HeaderLength * 8};
    CCHmacInit(&mac, kCCHmacAlgSHA512, key, kCCKeySizeAES256);
    CCHmacUpdate(&mac, envelope, HeaderLength + IVLength + ciphertextLength);
    CCHmacUpdate(&mac, associatedLength, sizeof(associatedLength));
    CCHmacFinal(&mac, digest);
    memcpy(tag, digest, TagLength);
    Erase(digest, sizeof(digest));
    Erase(&mac, sizeof(mac));
}

static BOOL TagsMatch(const uint8_t *expected, const uint8_t *received) {
    volatile uint8_t difference = 0;
    for (size_t index = 0; index < TagLength; index++) difference |= expected[index] ^ received[index];
    return difference == 0;
}

NSData *YTNextSealBackup(NSData *archive, NSString *password, NSUInteger maximumBytes) {
    if (archive.length == 0 || archive.length > maximumBytes ||
        archive.length > NSUIntegerMax - YTNextSealedBackupOverhead || !YTNextBackupPasswordIsValid(password)) return nil;
    NSMutableData *sealed = [NSMutableData dataWithLength:archive.length + YTNextSealedBackupOverhead];
    uint8_t *envelope = sealed.mutableBytes;
    memcpy(envelope, Magic, sizeof(Magic));
    envelope[sizeof(Magic)] = Version;
    if (SecRandomCopyBytes(kSecRandomDefault, SaltLength + IVLength, envelope + sizeof(Magic) + 1) != errSecSuccess) return nil;

    uint8_t keys[KeyLength] = {0};
    size_t encryptedLength = 0;
    CCCryptorStatus status = kCCParamError;
    if (DeriveKeys(password, envelope + sizeof(Magic) + 1, keys)) {
        status = CCCrypt(kCCEncrypt, kCCAlgorithmAES, kCCOptionPKCS7Padding, keys + kCCKeySizeAES256,
            kCCKeySizeAES256, envelope + HeaderLength, archive.bytes, archive.length, envelope + HeaderLength + IVLength,
            archive.length + kCCBlockSizeAES128, &encryptedLength);
    }
    if (status == kCCSuccess) {
        ComputeTag(keys, envelope, encryptedLength, envelope + HeaderLength + IVLength + encryptedLength);
    }
    Erase(keys, sizeof(keys));
    if (status != kCCSuccess) return nil;
    sealed.length = HeaderLength + IVLength + encryptedLength + TagLength;
    return sealed;
}

NSData *YTNextUnsealBackup(NSData *document, NSString *password, NSUInteger maximumBytes) {
    if (document.length < YTNextSealedBackupOverhead || !YTNextIsSealedBackup(document)) return nil;
    const uint8_t *envelope = document.bytes;
    size_t ciphertextLength = document.length - HeaderLength - IVLength - TagLength;
    if (envelope[sizeof(Magic)] != Version || ciphertextLength % kCCBlockSizeAES128 != 0 ||
        ciphertextLength - kCCBlockSizeAES128 > maximumBytes) return nil;

    uint8_t keys[KeyLength] = {0};
    uint8_t expected[TagLength] = {0};
    NSMutableData *opened = nil;
    if (DeriveKeys(password, envelope + sizeof(Magic) + 1, keys)) {
        ComputeTag(keys, envelope, ciphertextLength, expected);
        const uint8_t *ciphertext = envelope + HeaderLength + IVLength;
        if (TagsMatch(expected, ciphertext + ciphertextLength)) {
            opened = [NSMutableData dataWithLength:ciphertextLength];
            size_t plaintextLength = 0;
            CCCryptorStatus status = CCCrypt(kCCDecrypt, kCCAlgorithmAES, kCCOptionPKCS7Padding, keys + kCCKeySizeAES256,
                kCCKeySizeAES256, envelope + HeaderLength, ciphertext, ciphertextLength, opened.mutableBytes,
                opened.length, &plaintextLength);
            if (status == kCCSuccess && plaintextLength > 0 && plaintextLength <= maximumBytes) {
                opened.length = plaintextLength;
            } else {
                Erase(opened.mutableBytes, opened.length);
                opened = nil;
            }
        }
    }
    Erase(expected, sizeof(expected));
    Erase(keys, sizeof(keys));
    return opened;
}
