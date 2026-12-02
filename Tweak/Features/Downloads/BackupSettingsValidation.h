#import <Foundation/Foundation.h>

static NSString * const YTNextBackupPreferencePrefix = @"YTKACE.Preference.";

static inline BOOL YTNextBackupOwnsPreferenceKey(id key) {
    return [key isKindOfClass:NSString.class] &&
        [key hasPrefix:YTNextBackupPreferencePrefix] &&
        [key length] > YTNextBackupPreferencePrefix.length;
}

static inline BOOL YTNextBackupSettingsAreValid(id settings) {
    if (![settings isKindOfClass:NSDictionary.class]) return NO;
    for (id key in (NSDictionary *)settings) {
        if (!YTNextBackupOwnsPreferenceKey(key)) return NO;
    }
    return [NSPropertyListSerialization propertyList:settings
                                     isValidForFormat:NSPropertyListXMLFormat_v1_0];
}
