//
//  MPHomebrewSubprocessController.h
//  MacDown
//
//  The class is implemented in Swift (MPHomebrewSubprocessController.swift); this header
//  remains for the C function, which Swift exports with @_cdecl, and re-exports the class.
//

#import <Foundation/Foundation.h>
#import "MacDown-Swift.h"

void MPDetectHomebrewPrefixWithCompletionhandler(void(^handler)(NSString *));
