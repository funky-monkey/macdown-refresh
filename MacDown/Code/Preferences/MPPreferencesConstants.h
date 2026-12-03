//
//  MPPreferencesConstants.h
//
//  Notification names and keys that used to be declared (extern) in the
//  Objective-C preference headers. They are plain `static` constants now so that
//  they stay visible to Objective-C code (through the Swift bridging header) and
//  to Swift, with the same names and values. Notification names compare by
//  string value, so one copy per translation unit is equivalent.
//

#import <Foundation/Foundation.h>

// Was in MPPreferences.h.
static NSString * const MPDidDetectFreshInstallationNotification =
    @"MPDidDetectFreshInstallationNotificationName";

// Were in MPPreferencesViewController.h.
static NSString * const MPDidRequestPreviewRenderNotification =
    @"MPDidRequestPreviewRenderNotificationName";
static NSString * const MPDidRequestEditorSetupNotification =
    @"MPDidRequestEditorSetupNotificationName";

// Was in MPEditorPreferencesViewController.h.
static NSString * const MPDidRequestEditorSetupNotificationKeyName =
    @"MPDidRequestEditorSetupNotificationKeyNameKey";
