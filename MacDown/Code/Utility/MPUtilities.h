//
//  MPUtilities.h
//  MacDown
//
//  Created by Tzu-ping Chung  on 8/06/2014.
//  Copyright (c) 2014 Tzu-ping Chung . All rights reserved.
//
//  The functions are implemented in Swift (MPUtilities.swift) and exported with @_cdecl, which
//  cannot export constants: those are static here (and plain lets on the Swift side).
//

#import <Foundation/Foundation.h>

static NSString * const kMPStylesDirectoryName = @"Styles";
static NSString * const kMPStyleFileExtension = @"css";
static NSString * const kMPThemesDirectoryName = @"Themes";
static NSString * const kMPThemeFileExtension = @"style";
static NSString * const kMPPlugInsDirectoryName = @"PlugIns";
static NSString * const kMPPlugInFileExtension = @"plugin";

NSString *MPDataDirectory(NSString *relativePath);
NSString *MPPathToDataFile(NSString *name, NSString *dirPath);

NSArray *MPListEntriesForDirectory(
    NSString *dirName, NSString *(^processor)(NSString *absolutePath)
);

// Block factory for MPListEntriesForDirectory
NSString *(^MPFileNameHasExtensionProcessor(NSString *ext))(NSString *path);

BOOL MPCharacterIsWhitespace(unichar character);
BOOL MPCharacterIsNewline(unichar character);
BOOL MPStringIsNewline(NSString *str);

NSString *MPStylePathForName(NSString *name);
NSString *MPThemePathForName(NSString *name);
NSURL *MPHighlightingThemeURLForName(NSString *name);
NSString *MPReadFileOfPath(NSString *path);

NSDictionary *MPGetDataMap(NSString *name);

id MPGetObjectFromJavaScript(NSString *code, NSString *variableName);


static void (^MPDocumentOpenCompletionEmpty)(
        NSDocument *doc, BOOL wasOpen, NSError *error) = ^(
        NSDocument *doc, BOOL wasOpen, NSError *error) {

};
