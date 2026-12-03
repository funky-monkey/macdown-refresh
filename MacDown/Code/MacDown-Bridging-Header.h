//
//  MacDown-Bridging-Header.h
//
//  Objective-C headers that Swift code in the app target needs. Add an import
//  here only when a Swift file uses that Objective-C API.
//

#import <HBHandlebars/HBHandlebars.h>
#import <M13OrderedDictionary/M13OrderedDictionary.h>

// One file per migration area, so parallel work does not collide.
#import "Bridging/Utilities.h"
#import "Bridging/Preferences.h"
#import "Bridging/Views.h"
#import "Bridging/Rendering.h"
#import "Bridging/Document.h"
