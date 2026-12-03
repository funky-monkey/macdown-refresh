//
//  MPUtilitiesWebCases.inc
//
//  Cases that need a run loop (WebView/DOM, subprocess). Shared by the oracle (the original Objective-C
//  implementations) and MPSwiftPortUtilitiesTests.m, like MPUtilitiesCases.inc. The includer provides the
//  headers (WebKit, DOMNode+Text.h, MPHomebrewSubprocessController.h).
//

@interface MPUWebLoadDelegate : NSObject
@property (copy) void (^onFinish)(void);
@end

@implementation MPUWebLoadDelegate
- (void)webView:(WebView *)sender didFinishLoadForFrame:(WebFrame *)frame
{
    if (self.onFinish)
        self.onFinish();
}
@end

static void MPUSpin(BOOL (^done)(void), NSTimeInterval timeout)
{
    NSDate *limit = [NSDate dateWithTimeIntervalSinceNow:timeout];
    while (!done() && [limit timeIntervalSinceNow] > 0)
        [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
}

static NSString *MPUCount(DOMNode *node)
{
    DOMNodeTextCount c = node.textCount;
    return [NSString stringWithFormat:@"%lu %lu %lu", (unsigned long)c.words, (unsigned long)c.characters,
            (unsigned long)c.characterWithoutSpaces];
}

// ---- MPPlugIn: fake bundles with scripted principal classes ----

static NSMutableArray<NSString *> *MPUPlugInLog;

@interface MPUPlugInFull : NSObject
- (NSString *)name;
- (void)plugInDidInitialize;
- (BOOL)run:(id)sender;
@end

@implementation MPUPlugInFull
- (NSString *)name { return @"Full \u00e9"; }
- (void)plugInDidInitialize { [MPUPlugInLog addObject:@"init"]; }
- (BOOL)run:(id)sender { [MPUPlugInLog addObject:[NSString stringWithFormat:@"run:%@", sender]]; return [sender isEqual:@"yes"]; }
@end

@interface MPUPlugInBare : NSObject
@end
@implementation MPUPlugInBare
@end

@interface MPUPlugInNilName : NSObject
- (NSString *)name;
@end
@implementation MPUPlugInNilName
- (NSString *)name { return nil; }
@end

@interface MPUFakeBundle : NSBundle
@property (assign) BOOL fakeLoaded;
@property (assign) BOOL loadSucceeds;
@property (assign) Class fakePrincipal;
@property (copy) NSURL *fakeURL;
@end

@implementation MPUFakeBundle
- (BOOL)isLoaded { return self.fakeLoaded; }
- (BOOL)loadAndReturnError:(NSError **)error
{
    [MPUPlugInLog addObject:@"load"];
    if (self.loadSucceeds)
        self.fakeLoaded = YES;
    return self.loadSucceeds;
}
- (Class)principalClass { return self.fakePrincipal; }
- (NSURL *)bundleURL { return self.fakeURL; }
@end

static MPUFakeBundle *MPUFakeBundleMake(Class principal, BOOL loaded, BOOL loads, NSString *path)
{
    MPUFakeBundle *b = [[MPUFakeBundle alloc] init];
    b.fakePrincipal = principal;
    b.fakeLoaded = loaded;
    b.loadSucceeds = loads;
    b.fakeURL = [NSURL fileURLWithPath:path];
    return b;
}

static NSDictionary<NSString *, NSString *> *MPUtilitiesPlugInCases(void)
{
    NSMutableDictionary<NSString *, NSString *> *out = [NSMutableDictionary dictionary];
    MPUPlugInLog = [NSMutableArray array];
    NSArray *fixtures = @[
        @[@"full", MPUFakeBundleMake([MPUPlugInFull class], YES, YES, @"/x/Full.plugin")],
        @[@"fullNotLoaded", MPUFakeBundleMake([MPUPlugInFull class], NO, YES, @"/x/Full.plugin")],
        @[@"loadFails", MPUFakeBundleMake([MPUPlugInFull class], NO, NO, @"/x/Fail.plugin")],
        @[@"bare", MPUFakeBundleMake([MPUPlugInBare class], YES, YES, @"/x/My Bare.plugin")],
        @[@"nilName", MPUFakeBundleMake([MPUPlugInNilName class], YES, YES, @"/x/Nil.name.plugin")],
        @[@"noPrincipal", MPUFakeBundleMake(Nil, YES, YES, @"/x/None.plugin")],
    ];
    for (NSArray *f in fixtures)
    {
        [MPUPlugInLog removeAllObjects];
        MPPlugIn *p = [[MPPlugIn alloc] initWithBundle:f[1]];
        NSMutableString *r = [NSMutableString stringWithFormat:@"plugin=%d name=%@", p != nil, p.name];
        [p plugInDidInitialize];
        [r appendFormat:@" runYes=%d runNo=%d", [p run:@"yes"], [p run:@"no"]];
        [r appendFormat:@" log=%@", [MPUPlugInLog componentsJoinedByString:@","]];
        out[[NSString stringWithFormat:@"plugin.%@", f[0]]] = r;
    }
    MPPlugIn *none = [[MPPlugIn alloc] initWithBundle:nil];
    out[@"plugin.nilBundle"] = [NSString stringWithFormat:@"%d", none != nil];
    MPPlugIn *bare = [[MPPlugIn alloc] initWithBundle:fixtures[3][1]];
    out[@"plugin.bare.run"] = [NSString stringWithFormat:@"%d", [bare run:@"yes"]];
    return out;
}

static NSDictionary<NSString *, NSString *> *MPUtilitiesWebCases(void)
{
    NSMutableDictionary<NSString *, NSString *> *out = [NSMutableDictionary dictionary];

    NSArray *pages = @[
        @"<html><head><title>t t t</title><style>x y z</style></head><body><p>Hello big world</p>"
        @"<script>var a = 1 2 3;</script><pre><code>code block here</code></pre>"
        @"<p>inline <code>some code</code> and <code></code> end</p>\n text </body></html>",
        @"<p></p>", @"",
        @"<p>one<br>two\nthree\r\nfour</p>",
        @"<p>café \U0001F600 emoji, don't stop-me 3.14 foo_bar</p>",
        @"<p>  spaced \t out words  </p>",
        @"<div><code>a</code><code>b c</code><pre><code>x y</code></pre><PRE><CODE>q</CODE></PRE></div>",
        @"<body><code><b>bold</b> code</code><code> </code></body>",
        @"<p>你好世界 こんにちは</p>",
        @"<ul><li>a</li><li>b <em>c</em></li></ul><!-- comment words here --><textarea>ta words</textarea>",
        @"<svg><style>s s</style><text>svg text</text></svg><noscript>no script</noscript>",
        @"<pre>pre text\nmore</pre><code>\n</code>",
    ];
    for (NSUInteger i = 0; i < pages.count; i++)
    {
        // By name: the test bundle does not link WebKit itself, the host app does.
        WebView *view = [[NSClassFromString(@"WebView") alloc] initWithFrame:NSMakeRect(0, 0, 400, 400)];
        __block BOOL loaded = NO;
        MPUWebLoadDelegate *delegate = [[MPUWebLoadDelegate alloc] init];
        delegate.onFinish = ^{ loaded = YES; };
        view.frameLoadDelegate = delegate;
        [view.mainFrame loadHTMLString:pages[i] baseURL:nil];
        MPUSpin(^BOOL{ return loaded; }, 10);
        DOMDocument *doc = view.mainFrame.DOMDocument;
        NSMutableString *r = [NSMutableString stringWithFormat:@"loaded=%d doc=%@", loaded, MPUCount(doc)];
        if (doc.body)
            [r appendFormat:@" body=%@", MPUCount(doc.body)];
        if (doc.documentElement)
            [r appendFormat:@" html=%@", MPUCount(doc.documentElement)];
        [r appendFormat:@" text=%@", MPUCount([doc createTextNode:@"two words"])];
        [r appendFormat:@" fragment=%@", MPUCount([doc createDocumentFragment])];
        out[[NSString stringWithFormat:@"dom.%lu", (unsigned long)i]] = r;
        view.frameLoadDelegate = nil;
    }

    // Homebrew: runs `brew` (relative path, so it normally fails to launch) and reports to the handler.
    __block int calls = 0;
    __block NSString *arg = @"unset";
    MPDetectHomebrewPrefixWithCompletionhandler(^(NSString *output) { calls++; arg = output ? [NSString stringWithFormat:@"'%@'", output] : @"nil"; });
    NSString *immediate = [NSString stringWithFormat:@"calls=%d arg=%@", calls, arg];
    MPUSpin(^BOOL{ return NO; }, 1.0);
    out[@"homebrew.prefix"] = [NSString stringWithFormat:@"immediate[%@] later[calls=%d arg=%@]", immediate, calls, arg];

    __block int calls2 = 0;
    __block NSString *arg2 = @"unset";
    MPHomebrewSubprocessController *c = [[MPHomebrewSubprocessController alloc] init];
    [c runWithCompletionHandler:^(NSString *output) { calls2++; arg2 = output ? @"string" : @"nil"; }];
    NSString *immediate2 = [NSString stringWithFormat:@"calls=%d arg=%@", calls2, arg2];
    MPUSpin(^BOOL{ return NO; }, 1.0);
    out[@"homebrew.noargs"] = [NSString stringWithFormat:@"immediate[%@] later[calls=%d arg=%@]", immediate2, calls2, arg2];
    return out;
}
