//
//  MPUtilitiesCases.inc
//
//  Cases run by both the original Objective-C implementations (the oracle, a scratch program built
//  from `git show cbe2b69:<path>`) and the Swift ports (MPSwiftPortUtilitiesTests.m). The oracle's
//  output is the expected dictionary in MPSwiftPortUtilitiesTests.m. Textually included, not compiled
//  on its own. The includer provides the headers and MPUTempDirectory().
//

static NSString *MPUDesc(id o)
{
    if (!o)
        return @"nil";
    if ([o isKindOfClass:[NSDictionary class]])
    {
        NSMutableArray *parts = [NSMutableArray array];
        for (NSString *k in [[o allKeys] sortedArrayUsingSelector:@selector(compare:)])
            [parts addObject:[NSString stringWithFormat:@"%@:%@", k, MPUDesc(o[k])]];
        return [NSString stringWithFormat:@"{%@}", [parts componentsJoinedByString:@","]];
    }
    if ([o isKindOfClass:[NSArray class]])
    {
        NSMutableArray *parts = [NSMutableArray array];
        for (id e in o)
            [parts addObject:MPUDesc(e)];
        return [NSString stringWithFormat:@"[%@]", [parts componentsJoinedByString:@","]];
    }
    if ([o isKindOfClass:[NSString class]])
        return [NSString stringWithFormat:@"'%@'", o];
    if ([o isKindOfClass:[NSNull class]])
        return @"<null>";
    return [NSString stringWithFormat:@"%@(%@)", [o isKindOfClass:[NSNumber class]] ? @"num" : NSStringFromClass([o class]), o];
}

static NSString * const MPUUps = @"../../../../../../../../../../../..";

static NSString *MPUBool(BOOL b) { return b ? @"1" : @"0"; }

static void MPUWrite(NSString *path, NSData *data)
{
    [data writeToFile:path atomically:YES];
}

static NSDictionary<NSString *, NSString *> *MPUtilitiesCases(void)
{
    NSMutableDictionary<NSString *, NSString *> *out = [NSMutableDictionary dictionary];
    NSString *tmp = MPUTempDirectory();

    // ---- NSString+Lookup ----
    NSArray *strings = @[@"", @"abc", @"abc\ndef", @"\n", @"a\r\nb\r\n", @"  \t x\n\ty z",
                         @"line1\nline2\n\n  line4", @"\u00e9\U0001F600 \nx", @"\u2028a\u2029 b",
                         @"   ", @"x\n   "];
    for (NSUInteger i = 0; i < strings.count; i++)
    {
        NSString *s = strings[i];
        for (NSUInteger loc = 0; loc <= s.length + 2; loc++)
        {
            out[[NSString stringWithFormat:@"lookup.%lu.%lu", (unsigned long)i, (unsigned long)loc]] =
                [NSString stringWithFormat:@"%ld %lu %lu",
                 (long)[s locationOfFirstNewlineBefore:loc],
                 (unsigned long)[s locationOfFirstNewlineAfter:loc],
                 (unsigned long)[s locationOfFirstNonWhitespaceCharacterInLineBefore:loc]];
        }
    }
    NSUInteger bigLoc = NSUIntegerMax;
    out[@"lookup.max"] = [NSString stringWithFormat:@"%ld %lu %lu",
                          (long)[@"ab\ncd" locationOfFirstNewlineBefore:bigLoc],
                          (unsigned long)[@"ab\ncd" locationOfFirstNewlineAfter:bigLoc],
                          (unsigned long)[@"ab\ncd" locationOfFirstNonWhitespaceCharacterInLineBefore:bigLoc]];

    NSArray *patterns = @[@"[a-z]+", @"\\d", @"(", @"", @"\\n", @"^\\s*$", @"(a)(b)?"];
    NSArray *matchStrings = @[@"abc 12 de\n3", @"", @"ab\n\n  \nab", @"\u00e9a1"];
    for (NSString *p in patterns)
        for (NSString *s in matchStrings)
        {
            NSArray *m = [s matchesForPattern:p];
            NSMutableArray *r = [NSMutableArray array];
            for (NSTextCheckingResult *t in m)
                [r addObject:[NSString stringWithFormat:@"%@/%lu", NSStringFromRange(t.range),
                              (unsigned long)t.numberOfRanges]];
            out[[NSString stringWithFormat:@"matches.%@.%@", p, s]] =
                m ? [r componentsJoinedByString:@" "] : @"nil";
        }

    NSArray *fronts = @[@"---\ntitle: Hi\ntags: [a, b]\n---\nbody",
                        @"---\r\nk: v\r\n...\r\nrest",
                        @"no front", @"", @"---\n---\n", @"---\n: : bad\n---\n",
                        @"---\n- a\n- b\n---\n",
                        @"---\nkey: 1\nn: 2.5\nb: true\nnull: ~\nnested:\n  a: b\n---\nx",
                        @"text\n---\na: b\n---", @"---\n\n---", @"---\na: b\n----\nc",
                        @"---\ntitle: \u00e9\U0001F600\n---\nx", @"--- \na: b\n---"];
    for (NSUInteger i = 0; i < fronts.count; i++)
    {
        NSUInteger offset = 12345;
        id fm = [fronts[i] frontMatter:&offset];
        out[[NSString stringWithFormat:@"front.%lu", (unsigned long)i]] =
            [NSString stringWithFormat:@"%lu %@", (unsigned long)offset, MPUDesc(fm)];
        out[[NSString stringWithFormat:@"front.null.%lu", (unsigned long)i]] = MPUDesc([fronts[i] frontMatter:NULL]);
    }

    NSArray *titles = @[@"# One\nbody", @"text\n## Two\n# One", @"### Three", @"#### Four\n##### Five",
                        @"###### Six", @"####### Seven", @"#NoSpace", @"", @"# \n", @"#  padded  \n",
                        @"x\n#\tTab title", @"# a\r\n## b", @"no title\nhere", @"## B\n### C"];
    for (NSUInteger i = 0; i < titles.count; i++)
        out[[NSString stringWithFormat:@"title.%lu", (unsigned long)i]] = MPUDesc([titles[i] titleString]);

    NSArray *exts = @[@[@"a.md", @"md"], @[@"a.MD", @"md"], @[@"a", @""], @[@".md", @"md"],
                      @[@"a.tar.gz", @"gz"], @[@"x.md/", @"md"], @[@"", @""], @[@"a.", @""],
                      @[@"dir/a.markdown", @"markdown"]];
    for (NSArray *e in exts)
        out[[NSString stringWithFormat:@"hasExt.%@.%@", e[0], e[1]]] = MPUBool([e[0] hasExtension:e[1]]);

    // ---- MPUtilities ----
    NSString *root = MPDataDirectory(nil);
    NSString *(^strip)(NSString *) = ^NSString *(NSString *s) {
        if (!s) return @"nil";
        s = [s stringByReplacingOccurrencesOfString:[NSString stringWithFormat:@"%@/%@%@", root, MPUUps, tmp]
                                         withString:@"<TMP>"];
        s = [s stringByReplacingOccurrencesOfString:root withString:@"<ROOT>"];
        return [s stringByReplacingOccurrencesOfString:tmp withString:@"<TMP>"];
    };
    out[@"util.dataDirectory.nil"] = strip(MPDataDirectory(nil));
    out[@"util.dataDirectory.sub"] = strip(MPDataDirectory(@"a/b"));
    out[@"util.dataDirectory.empty"] = strip(MPDataDirectory(@""));
    out[@"util.dataDirectory.slash"] = strip(MPDataDirectory(@"/x/"));
    out[@"util.pathToDataFile"] = strip(MPPathToDataFile(@"n.css", @"d"));
    out[@"util.pathToDataFile.nildir"] = strip(MPPathToDataFile(@"n.css", nil));
    for (NSString *n in @[@"foo", @"foo.css", @"foo.CSS", @"a.b", @"a.style", @"dir/x", @"a b", @"\u00e9.css"])
    {
        out[[NSString stringWithFormat:@"util.stylePath.%@", n]] = strip(MPStylePathForName(n));
        out[[NSString stringWithFormat:@"util.themePath.%@", n]] = strip(MPThemePathForName(n));
    }
    out[@"util.stylePath.nil"] = strip(MPStylePathForName(nil));

    unichar chars[] = {0x00, 0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x20, 0x61, 0x85, 0xA0, 0x1680, 0x2000, 0x200B,
                       0x2028, 0x2029, 0x202F, 0x3000, 0xFEFF, 0xD800, 0xDC00};
    NSMutableString *ws = [NSMutableString string];
    NSMutableString *nl = [NSMutableString string];
    for (NSUInteger i = 0; i < sizeof(chars) / sizeof(chars[0]); i++)
    {
        [ws appendString:MPUBool(MPCharacterIsWhitespace(chars[i]))];
        [nl appendString:MPUBool(MPCharacterIsNewline(chars[i]))];
    }
    out[@"util.isWhitespace"] = ws;
    out[@"util.isNewline"] = nl;
    NSMutableString *sn = [NSMutableString string];
    for (NSString *s in @[@"\n", @"\r", @"\r\n", @"", @"a", [NSString stringWithFormat:@"%C", (unichar)0x2028], [NSString stringWithFormat:@"%C", (unichar)0x85], @"\n\n", @"\U0001F600"])
        [sn appendString:MPUBool(MPStringIsNewline(s))];
    out[@"util.stringIsNewline"] = sn;

    NSString *good = [tmp stringByAppendingPathComponent:@"read-good.txt"];
    MPUWrite(good, [@"h\u00e9llo\n\U0001F600" dataUsingEncoding:NSUTF8StringEncoding]);
    NSString *empty = [tmp stringByAppendingPathComponent:@"read-empty.txt"];
    MPUWrite(empty, [NSData data]);
    NSString *bad = [tmp stringByAppendingPathComponent:@"read-bad.txt"];
    MPUWrite(bad, [NSData dataWithBytes:"\xff\xfe\xfd" length:3]);
    NSString *bom = [tmp stringByAppendingPathComponent:@"read-bom.txt"];
    MPUWrite(bom, [NSData dataWithBytes:"\xef\xbb\xbfhi" length:5]);
    NSString *utf16 = [tmp stringByAppendingPathComponent:@"read-utf16.txt"];
    MPUWrite(utf16, [@"hi" dataUsingEncoding:NSUTF16StringEncoding]);
    for (NSString *p in @[good, empty, bad, bom, utf16, [tmp stringByAppendingPathComponent:@"missing"], tmp])
    {
        NSString *r = MPReadFileOfPath(p);
        out[[NSString stringWithFormat:@"util.read.%@", strip(p)]] =
            r ? [NSString stringWithFormat:@"%lu %@", (unsigned long)r.length, r] : @"nil";
    }

    // Directory listings, reached from the data directory through ".." components.
    NSString *listDir = [tmp stringByAppendingPathComponent:@"list"];
    [[NSFileManager defaultManager] createDirectoryAtPath:listDir withIntermediateDirectories:YES attributes:nil error:NULL];
    MPUWrite([listDir stringByAppendingPathComponent:@"a.plugin"], [NSData data]);
    MPUWrite([listDir stringByAppendingPathComponent:@"b.txt"], [NSData data]);
    MPUWrite([listDir stringByAppendingPathComponent:@"c.PLUGIN"], [NSData data]);
    MPUWrite([listDir stringByAppendingPathComponent:@"d.e.plugin"], [NSData data]);
    [[NSFileManager defaultManager] createDirectoryAtPath:[listDir stringByAppendingPathComponent:@"dir.plugin"]
                              withIntermediateDirectories:YES attributes:nil error:NULL];
    NSString *emptyDir = [tmp stringByAppendingPathComponent:@"emptydir"];
    [[NSFileManager defaultManager] createDirectoryAtPath:emptyDir withIntermediateDirectories:YES attributes:nil error:NULL];
    NSString *(^rel)(NSString *) = ^NSString *(NSString *abs) {
        return [MPUUps stringByAppendingString:abs];
    };
    NSArray *(^sorted)(NSArray *) = ^NSArray *(NSArray *a) {
        NSMutableArray *m = [NSMutableArray array];
        for (NSString *s in a) [m addObject:strip(s)];
        return [m sortedArrayUsingSelector:@selector(compare:)];
    };
    out[@"util.list.nilprocessor"] = MPUDesc(sorted(MPListEntriesForDirectory(rel(listDir), nil)));
    out[@"util.list.plugin"] = MPUDesc(sorted(MPListEntriesForDirectory(rel(listDir), MPFileNameHasExtensionProcessor(@"plugin"))));
    out[@"util.list.nilext"] = MPUDesc(sorted(MPListEntriesForDirectory(rel(listDir), MPFileNameHasExtensionProcessor(nil))));
    out[@"util.list.txt"] = MPUDesc(sorted(MPListEntriesForDirectory(rel(listDir), MPFileNameHasExtensionProcessor(@"txt"))));
    out[@"util.list.empty"] = MPUDesc(sorted(MPListEntriesForDirectory(rel(emptyDir), nil)));
    out[@"util.list.missing"] = MPUDesc(sorted(MPListEntriesForDirectory(rel([tmp stringByAppendingPathComponent:@"nope"]), nil)));
    out[@"util.list.custom"] = MPUDesc(sorted(MPListEntriesForDirectory(rel(listDir), ^NSString *(NSString *p) {
        return [p hasSuffix:@"b.txt"] ? nil : p.lastPathComponent.uppercaseString;
    })));
    NSString *(^proc)(NSString *) = MPFileNameHasExtensionProcessor(@"plugin");
    out[@"util.processor.direct"] = [NSString stringWithFormat:@"%@ %@ %@",
                                     MPUDesc(proc([listDir stringByAppendingPathComponent:@"a.plugin"])),
                                     MPUDesc(proc([listDir stringByAppendingPathComponent:@"gone.plugin"])),
                                     MPUDesc(proc(@"/"))];
    out[@"util.dataMap.missing"] = MPUDesc(MPGetDataMap(@"definitely-not-there"));

    NSString *code = (@"var obj = { foo: 'bar', baz: 42, deep: { a: [1, 2, { b: null }] } };"
                      @"var arr = [0, null, {}, 'x', 1.5, true];"
                      @"var s = 'h\\u00e9llo'; var n = null; var str = 'abc'; var num = 3;"
                      @"var w = ['\\u00e9']; var big = [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20];"
                      @"var o2 = {k:'\\u00e9\\u00e9\\u00e9'}; var d = new Date(0);");
    for (NSString *v in @[@"obj", @"arr", @"s", @"n", @"str", @"num", @"w", @"big", @"o2", @"d"])
        out[[NSString stringWithFormat:@"util.js.%@", v]] = MPUDesc(MPGetObjectFromJavaScript(code, v));
    out[@"util.js.empty"] = MPUDesc(MPGetObjectFromJavaScript(@"", @"obj"));
    out[@"util.js.nilcode"] = MPUDesc(MPGetObjectFromJavaScript(nil, @"obj"));
    out[@"util.js.syntax"] = MPUDesc(MPGetObjectFromJavaScript(@"var obj = {", @"obj"));
    out[@"util.js.throws"] = MPUDesc(MPGetObjectFromJavaScript(@"throw new Error('x'); var obj = {};", @"obj"));
    out[@"util.js.cyclic"] = MPUDesc(MPGetObjectFromJavaScript(@"var obj = {}; obj.self = obj;", @"obj"));

    // ---- MPFileType ----
    NSMutableString *ft = [NSMutableString string];
    for (NSString *e in @[@"md", @"MD", @"markdown", @"Markdown", @"rmd", @"Rmd", @"RMD", @"tex", @"LaTeX",
                          @"latex", @"txt", @"", @".md", @"mdx"])
        [ft appendFormat:@"%lu", (unsigned long)[MPFileTypeHelper fileTypeForExtension:e]];
    [ft appendFormat:@" %lu", (unsigned long)[MPFileTypeHelper fileTypeForExtension:nil]];
    out[@"filetype.extension"] = ft;
    ft = [NSMutableString string];
    for (NSString *u in @[@"net.daringfireball.markdown", @"com.macdown.rmarkdown", @"com.macdown.latex",
                          @"public.plain-text", @"public.text", @"", @"NET.DARINGFIREBALL.MARKDOWN"])
        [ft appendFormat:@"%lu", (unsigned long)[MPFileTypeHelper fileTypeForUTI:u]];
    [ft appendFormat:@" %lu", (unsigned long)[MPFileTypeHelper fileTypeForUTI:nil]];
    out[@"filetype.uti"] = ft;
    ft = [NSMutableString string];
    for (NSUInteger t = 0; t <= 5; t++)
        [ft appendFormat:@"%@/%@/%@ ", [MPFileTypeHelper extensionForFileType:(MPFileType)t],
         [MPFileTypeHelper typeNameForFileType:(MPFileType)t],
         MPUBool([MPFileTypeHelper supportsPreviewForFileType:(MPFileType)t])];
    out[@"filetype.names"] = ft;
    out[@"filetype.enum"] = [NSString stringWithFormat:@"%lu %lu %lu %lu", (unsigned long)MPFileTypeMarkdown,
                             (unsigned long)MPFileTypeRMarkdown, (unsigned long)MPFileTypeLaTeX,
                             (unsigned long)MPFileTypeUnknown];

    // ---- MPAsset ----
    NSString *js = [tmp stringByAppendingPathComponent:@"a.js"];
    MPUWrite(js, [@"console.log('\u00e9');\n\n" dataUsingEncoding:NSUTF8StringEncoding]);
    NSString *plain = [tmp stringByAppendingPathComponent:@"a.css"];
    MPUWrite(plain, [@"a { b: \"c\" } /* <&> {{x}} */" dataUsingEncoding:NSUTF8StringEncoding]);
    NSString *crlf = [tmp stringByAppendingPathComponent:@"crlf.js"];
    MPUWrite(crlf, [@"x\r\n" dataUsingEncoding:NSUTF8StringEncoding]);
    NSString *emptyf = [tmp stringByAppendingPathComponent:@"empty.js"];
    MPUWrite(emptyf, [NSData data]);
    NSArray *urls = @[[NSURL fileURLWithPath:js], [NSURL fileURLWithPath:plain], [NSURL fileURLWithPath:crlf],
                      [NSURL fileURLWithPath:emptyf], [NSURL fileURLWithPath:[tmp stringByAppendingPathComponent:@"missing.js"]],
                      [NSURL URLWithString:@"http://example.com/a b.js?x=1&y=<2>"], [NSURL URLWithString:@"https://example.com/x.css"],
                      (id)[NSNull null]];
    NSArray *makers = @[@"MPAsset", @"MPStyleSheet", @"MPScript", @"MPEmbeddedScript"];
    for (NSString *cn in makers)
    {
        Class c = NSClassFromString(cn);
        for (NSUInteger ui = 0; ui < urls.count; ui++)
        {
            NSURL *u = [urls[ui] isKindOfClass:[NSURL class]] ? urls[ui] : nil;
            for (NSString *type in @[@"", @"text/x-custom", @"<b>"])
            {
                id asset;
                if ([type isEqualToString:@""])
                    asset = [[c alloc] initWithURL:u andType:nil];
                else
                    asset = [c assetWithURL:u andType:type];
                for (NSInteger opt = 0; opt <= 2; opt++)
                {
                    NSString *h;
                    if ([cn isEqualToString:@"MPAsset"])
                    {
                        @try { h = [asset htmlForOption:(MPAssetOption)opt]; }
                        @catch (NSException *e) { h = [NSString stringWithFormat:@"EXC %@", e.name]; }
                    }
                    else
                        h = [asset htmlForOption:(MPAssetOption)opt];
                    out[[NSString stringWithFormat:@"asset.%@.%lu.%@.%ld", cn, (unsigned long)ui, type, (long)opt]] =
                        strip(h);
                }
            }
        }
    }
    out[@"asset.noargs"] = [NSString stringWithFormat:@"%@ %@ %@",
        [[MPStyleSheet CSSWithURL:nil] htmlForOption:MPAssetFullLink],
        [[MPScript javaScriptWithURL:nil] htmlForOption:MPAssetFullLink],
        @"-"];
    out[@"asset.classes"] = [NSString stringWithFormat:@"%@ %@ %@ %@",
                             NSStringFromClass([[MPStyleSheet CSSWithURL:nil] class]),
                             NSStringFromClass([[MPScript javaScriptWithURL:nil] class]),
                             NSStringFromClass([[MPEmbeddedScript javaScriptWithURL:nil] class]),
                             NSStringFromClass([[MPEmbeddedScript assetWithURL:nil andType:nil] class])];
    out[@"asset.constants"] = [@[kMPCSSType, kMPJavaScriptType, kMPMathJaxConfigType] componentsJoinedByString:@" "];
    out[@"asset.enum"] = [NSString stringWithFormat:@"%ld %ld %ld", (long)MPAssetNone, (long)MPAssetEmbedded, (long)MPAssetFullLink];

    // ---- NSUserDefaults+Suite ----
    NSString *suite = [NSString stringWithFormat:@"org.macdown.swiftport.%@", tmp.lastPathComponent];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    out[@"suite.initial"] = MPUDesc([defaults objectForKey:@"k" inSuiteNamed:suite]);
    [defaults setObject:@"v\u00e9" forKey:@"k" inSuiteNamed:suite];
    out[@"suite.string"] = MPUDesc([defaults objectForKey:@"k" inSuiteNamed:suite]);
    [defaults setObject:@42 forKey:@"n" inSuiteNamed:suite];
    out[@"suite.number"] = MPUDesc([defaults objectForKey:@"n" inSuiteNamed:suite]);
    [defaults setObject:@[@1, @"a", @{@"x": @YES}] forKey:@"a" inSuiteNamed:suite];
    out[@"suite.array"] = MPUDesc([defaults objectForKey:@"a" inSuiteNamed:suite]);
    NSUserDefaults *suited = [[NSUserDefaults alloc] initWithSuiteNamed:suite];
    out[@"suite.init"] = MPUDesc([suited objectForKey:@"k"]);
    out[@"suite.init.class"] = NSStringFromClass([suited class]);
    [defaults setObject:nil forKey:@"k" inSuiteNamed:suite];
    out[@"suite.removed"] = MPUDesc([defaults objectForKey:@"k" inSuiteNamed:suite]);
    out[@"suite.standard.untouched"] = MPUDesc([defaults objectForKey:@"n"]);
    for (NSString *k in @[@"k", @"n", @"a"])
        [defaults setObject:nil forKey:k inSuiteNamed:suite];
    [[NSFileManager defaultManager] removeItemAtPath:
        [[NSString stringWithFormat:@"~/Library/Preferences/%@.plist", suite] stringByExpandingTildeInPath] error:NULL];

    // ---- MPMathJaxListener ----
    MPMathJaxListener *l = [[MPMathJaxListener alloc] init];
    __block NSInteger hits = 0;
    out[@"mathjax.rawBefore"] = MPUDesc([l valueForKey:@"_callbacks"]);
    [l invokeCallbackForKey:@"none"];
    out[@"mathjax.rawAfterInvoke"] = MPUDesc([l valueForKey:@"_callbacks"]);
    [l addCallback:^{ hits += 1; } forKey:@"a"];
    [l addCallback:^{ hits += 10; } forKey:@"b"];
    [l invokeCallbackForKey:@"a"];
    [l invokeCallbackForKey:@"a"];
    [l invokeCallbackForKey:@"b"];
    [l invokeCallbackForKey:@"c"];
    [l addCallback:^{ hits += 100; } forKey:@"a"];
    [l invokeCallbackForKey:@"a"];
    out[@"mathjax.hits"] = [NSString stringWithFormat:@"%ld", (long)hits];
    out[@"mathjax.raw"] = [NSString stringWithFormat:@"%@ %@", NSStringFromClass([[l valueForKey:@"_callbacks"] class]),
                           MPUDesc([[[l valueForKey:@"_callbacks"] allKeys] sortedArrayUsingSelector:@selector(compare:)])];
    out[@"mathjax.selectors"] = [NSString stringWithFormat:@"%@%@%@%@",
        MPUBool([MPMathJaxListener isSelectorExcludedFromWebScript:@selector(invokeCallbackForKey:)]),
        MPUBool([MPMathJaxListener isSelectorExcludedFromWebScript:@selector(addCallback:forKey:)]),
        MPUBool([MPMathJaxListener isSelectorExcludedFromWebScript:@selector(init)]),
        MPUBool([MPMathJaxListener isSelectorExcludedFromWebScript:@selector(valueForKey:)])];
    NSMutableString *keys = [NSMutableString string];
    const char *keyNames[] = {"_callbacks", "callbacks", "_callbacksX", "_call", "", "_callbacks\0x", "_CALLBACKS", "x_callbacks"};
    for (NSUInteger i = 0; i < sizeof(keyNames) / sizeof(keyNames[0]); i++)
        [keys appendString:MPUBool([MPMathJaxListener isKeyExcludedFromWebScript:keyNames[i]])];
    out[@"mathjax.keys"] = keys;
    return out;
}
