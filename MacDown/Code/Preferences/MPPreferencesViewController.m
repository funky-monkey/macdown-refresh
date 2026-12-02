//
//  MPPreferencesViewController.m
//  MacDown
//
//  Created by Tzu-ping Chung  on 7/06/2014.
//  Copyright (c) 2014 Tzu-ping Chung . All rights reserved.
//

#import "MPPreferencesViewController.h"
#import "MPPreferences.h"


NSString * const MPDidRequestPreviewRenderNotification =
    @"MPDidRequestPreviewRenderNotificationName";
NSString * const MPDidRequestEditorSetupNotification =
    @"MPDidRequestEditorSetupNotificationName";

// Wide enough that all preference tabs fit in the toolbar instead of
// collapsing into the "»" overflow menu.
static const CGFloat MPPreferencesMinimumWidth = 560.0;

@implementation MPPreferencesViewController

- (void)loadView
{
    [super loadView];
    NSRect frame = self.view.frame;
    // Fixed xib sizes predate larger modern controls: never clip a pane, grow
    // it to the height its Auto Layout content needs.
    frame.size.height = MAX(NSHeight(frame), self.view.fittingSize.height);
    frame.size.width = MAX(NSWidth(frame), MPPreferencesMinimumWidth);
    self.view.frame = frame;
}

- (id)init
{
    return [self initWithNibName:NSStringFromClass(self.class)
                          bundle:nil];
}

- (MPPreferences *)preferences
{
    return [MPPreferences sharedInstance];
}

@end
