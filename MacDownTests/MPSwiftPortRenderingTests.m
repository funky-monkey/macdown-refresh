//
//  MPSwiftPortRenderingTests.m
//  MacDownTests
//
//  Pins the behaviour of MPRenderer (Markdown -> HTML page, scripts, stylesheets,
//  export, preference-change detection). The expected values in
//  MPSwiftPortRenderingGolden.h were recorded by running the original Objective-C
//  implementation on the same inputs; the Swift port must reproduce them exactly.
//
//  To re-record (only ever against a known-good implementation):
//    TEST_RUNNER_MP_RENDER_ORACLE_OUT=/tmp/oracle.json xcodebuild ... test
//  then convert with Tools/swift-ports/rendering-golden.py.
//

#import <XCTest/XCTest.h>
#import <CommonCrypto/CommonDigest.h>
#import "document.h"
#import "html.h"
#import "MacDown-Swift.h"
#import "MPSwiftPortRenderingGolden.h"


// Renderer flags from hoedown_html_patch.h (not importable from the test target).
static int const kTaskList = 1 << 4;
static int const kLineNumbers = 1 << 5;
static int const kInformation = 1 << 6;


#pragma mark - Stub data source / delegate

@interface MPRenderingStub : NSObject <MPRendererDataSource, MPRendererDelegate>
@property (copy) NSString *markdown;
@property (copy) NSString *title;
@property int extensions;
@property BOOL smartyPants;
@property BOOL toc;
@property (copy) NSString *styleName;
@property BOOL frontMatter;
@property BOOL syntaxHighlighting;
@property BOOL mermaid;
@property BOOL graphviz;
@property BOOL wavedrom;
@property MPCodeBlockAccessoryType accessory;
@property BOOL mathJax;
@property (copy) NSString *themeName;
@property (copy) NSString *output;
@property NSUInteger outputCount;
@end

@implementation MPRenderingStub

- (BOOL)rendererLoading { return NO; }
- (NSString *)rendererMarkdown:(MPRenderer *)renderer { return self.markdown; }
- (NSString *)rendererHTMLTitle:(MPRenderer *)renderer { return self.title; }
- (int)rendererExtensions:(MPRenderer *)renderer { return self.extensions; }
- (BOOL)rendererHasSmartyPants:(MPRenderer *)renderer { return self.smartyPants; }
- (BOOL)rendererRendersTOC:(MPRenderer *)renderer { return self.toc; }
- (NSString *)rendererStyleName:(MPRenderer *)renderer { return self.styleName; }
- (BOOL)rendererDetectsFrontMatter:(MPRenderer *)renderer { return self.frontMatter; }
- (BOOL)rendererHasSyntaxHighlighting:(MPRenderer *)renderer { return self.syntaxHighlighting; }
- (BOOL)rendererHasMermaid:(MPRenderer *)renderer { return self.mermaid; }
- (BOOL)rendererHasGraphviz:(MPRenderer *)renderer { return self.graphviz; }
- (BOOL)rendererHasWavedrom:(MPRenderer *)renderer { return self.wavedrom; }
- (MPCodeBlockAccessoryType)rendererCodeBlockAccesory:(MPRenderer *)renderer { return self.accessory; }
- (BOOL)rendererHasMathJax:(MPRenderer *)renderer { return self.mathJax; }
- (NSString *)rendererHighlightingThemeName:(MPRenderer *)renderer { return self.themeName; }
- (void)renderer:(MPRenderer *)renderer didProduceHTMLOutput:(NSString *)html
{
    self.output = html;
    self.outputCount++;
}

@end


#pragma mark - Helpers

static NSString *MPSHA(NSString *s)
{
    NSData *d = [s dataUsingEncoding:NSUTF8StringEncoding];
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(d.bytes, (CC_LONG)d.length, digest);
    NSMutableString *hex = [NSMutableString string];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++)
        [hex appendFormat:@"%02x", digest[i]];
    return hex;
}

// Machine-independent form of a page: bundle and data-directory paths removed.
static NSString *MPNormalize(NSString *s)
{
    if (!s)
        return @"<nil>";
    NSBundle *bundle = [NSBundle mainBundle];
    NSString *bundleURL = bundle.bundleURL.absoluteString;
    if ([bundleURL hasSuffix:@"/"])
        bundleURL = [bundleURL substringToIndex:bundleURL.length - 1];
    s = [s stringByReplacingOccurrencesOfString:bundleURL withString:@"<APP>"];
    s = [s stringByReplacingOccurrencesOfString:bundle.bundlePath withString:@"<APP>"];
    // The user's data directory (styles live there), in path and URL form.
    NSRegularExpression *data = [NSRegularExpression
        regularExpressionWithPattern:@"/[^\"'<>]*?/Library/Application(?: |%20)Support/[^/\"'<>]+"
                             options:0 error:NULL];
    s = [data stringByReplacingMatchesInString:s options:0
                                         range:NSMakeRange(0, s.length)
                                  withTemplate:@"<DATA>"];
    return s;
}

// Short stand-in for big pages (embedded stylesheets and scripts).
// The base stylesheet is read from the user's data directory, so its content is
// machine-dependent; it is replaced by a placeholder when asked.
static NSString *MPDigest(NSString *s, BOOL dropFirstStyle)
{
    s = MPNormalize(s);
    if (dropFirstStyle)
    {
        NSRegularExpression *style = [NSRegularExpression
            regularExpressionWithPattern:@"<style type=\"text/css\">\n.*?\n</style>"
                                 options:NSRegularExpressionDotMatchesLineSeparators error:NULL];
        NSTextCheckingResult *m = [style firstMatchInString:s options:0 range:NSMakeRange(0, s.length)];
        if (m)
            s = [s stringByReplacingCharactersInRange:m.range withString:@"<style:base>"];
    }
    return [NSString stringWithFormat:@"len=%lu sha256=%@", (unsigned long)s.length, MPSHA(s)];
}

static void MPWait(BOOL (^done)(void))
{
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:20];
    while (!done() && [deadline timeIntervalSinceNow] > 0)
    {
        [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode
                                 beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.005]];
    }
}

static int const kAllExtensions =
    HOEDOWN_EXT_TABLES | HOEDOWN_EXT_FENCED_CODE | HOEDOWN_EXT_FOOTNOTES
    | HOEDOWN_EXT_AUTOLINK | HOEDOWN_EXT_STRIKETHROUGH | HOEDOWN_EXT_UNDERLINE
    | HOEDOWN_EXT_HIGHLIGHT | HOEDOWN_EXT_QUOTE | HOEDOWN_EXT_SUPERSCRIPT
    | HOEDOWN_EXT_MATH | HOEDOWN_EXT_NO_INTRA_EMPHASIS | HOEDOWN_EXT_SPACE_HEADERS
    | HOEDOWN_EXT_MATH_EXPLICIT;

static int const kStdExtensions =
    HOEDOWN_EXT_TABLES | HOEDOWN_EXT_FENCED_CODE | HOEDOWN_EXT_FOOTNOTES
    | HOEDOWN_EXT_AUTOLINK | HOEDOWN_EXT_STRIKETHROUGH | HOEDOWN_EXT_NO_INTRA_EMPHASIS
    | HOEDOWN_EXT_SPACE_HEADERS;

// A stub for a named option profile.
static MPRenderingStub *MPStub(NSString *profile, NSString *markdown)
{
    MPRenderingStub *s = [[MPRenderingStub alloc] init];
    s.markdown = markdown;
    s.title = @"Title <1> & more";
    s.styleName = @"Sepia Cocoa";
    s.themeName = @"Tomorrow";
    if ([profile isEqualToString:@"std"])
    {
        s.extensions = kStdExtensions;
    }
    else if ([profile isEqualToString:@"all"])
    {
        s.extensions = kAllExtensions;
        s.smartyPants = YES;
        s.toc = YES;
        s.frontMatter = YES;
        s.syntaxHighlighting = YES;
        s.accessory = MPCodeBlockAccessoryCustom;
    }
    return s;
}

static int MPFlags(NSString *profile)
{
    if ([profile isEqualToString:@"std"])
        return kTaskList;
    if ([profile isEqualToString:@"all"])
    {
        return kTaskList | kLineNumbers
            | HOEDOWN_HTML_HARD_WRAP | kInformation;
    }
    return 0;
}

// Renders through the public API (parse on the background queue, render on main).
static NSString *MPRenderPage(MPRenderer *renderer, MPRenderingStub *stub)
{
    NSUInteger before = stub.outputCount;
    [renderer parseAndRenderNow];
    MPWait(^BOOL{ return stub.outputCount > before; });
    return stub.output;
}

static MPRenderer *MPNewRenderer(MPRenderingStub *stub, int flags)
{
    MPRenderer *renderer = [[MPRenderer alloc] init];
    renderer.dataSource = stub;
    renderer.delegate = stub;
    renderer.rendererFlags = flags;
    return renderer;
}


#pragma mark - Corpus

static NSDictionary<NSString *, NSString *> *MPCorpus(void)
{
    return @{
        @"empty": @"",
        @"plain": @"Hello, world.\n",
        @"paragraphs": @"One\n\nTwo  \nthree\nfour\n\n\n\nFive\n",
        @"emphasis": @"*a* **b** ***c*** _d_ __e__ snake_case_word ~~gone~~ ==marked== ++under++ x^2 \"quoted\"\n",
        @"headings": @"# One\n\n## Two\n\n### Three\n\n#### Four\n\n##### Five\n\n###### Six\n\nSetext\n======\n\nSub\n---\n",
        @"toc": @"[TOC]\n\n# Alpha\n\n## Beta *x*\n\n## Beta *x*\n\n### Gamma `code`\n\n# Alpha\n\n####### too deep\n",
        @"toc_unicode": @"[toc]\n\n# Über uns\n\n## 日本語 Überschrift\n\n## Emoji 😀 heading\n",
        @"toc_twice": @"<p>[TOC]</p>\n\n[TOC]\n\n# Only\n\n[TOC]\n",
        @"lists": @"- a\n- b\n    - c\n    - d\n\n1. one\n2. two\n3. three\n\n* x\n\n* y\n",
        @"tasklist": @"- [ ] open\n- [x] done\n- [X] done2\n    - [ ] nested\n\n1. [ ] ordered\n",
        @"table": @"| a | b |\n|---|:-:|\n| 1 | 2 |\n| **3** | `4` |\n",
        @"footnote": @"Text[^1] and more[^note].\n\n[^1]: First.\n[^note]: Second\n    paragraph.\n",
        @"links": @"[a](http://example.com \"T\") <http://x.y> http://auto.link www.foo.com ![img](a.png) [ref][r]\n\n[r]: /ref\n",
        @"quote": @"> quote\n> more\n\n> > nested\n",
        @"hr_html": @"---\n\n***\n\n<div class=\"x\">raw <b>html</b></div>\n\n<script>alert(1)</script>\n",
        @"code_indented": @"    indented code\n    more\n\ntext\n",
        @"code_plain": @"```\nplain fence\n```\n",
        @"code_python": @"```python\nprint('hi')\n```\n",
        @"code_js_alias": @"```js\nvar a = 1;\n```\n\n```json\n{\"a\": 1}\n```\n",
        @"code_cpp": @"```cpp\nint main() {}\n```\n\n```c++\nint x;\n```\n",
        @"code_aliases": @"```objc\n@interface X\n@end\n```\n\n```rb\nputs 1\n```\n\n```sh\nls\n```\n\n```html\n<b>x</b>\n```\n\n```xml\n<a/>\n```\n\n```py\npass\n```\n",
        @"code_php_deps": @"```php\n<?php echo 1;\n```\n\n```ruby\nputs 1\n```\n\n```jsx\n<A/>\n```\n\n```scss\na { b: c }\n```\n",
        @"code_unknown": @"```nosuchlang\nx\n```\n\n```Python\nCaps\n```\n",
        @"code_info": @"```python:file.py\nx = 1\n```\n\n```:onlyinfo\ny\n```\n\n```js:a:b\nz\n```\n",
        @"code_mermaid": @"```mermaid\ngraph TD; A-->B;\n```\n",
        @"code_graphviz": @"```graphviz\ndigraph G { a -> b }\n```\n\n```gv\ndigraph { x }\n```\n",
        @"code_wavedrom": @"```wavedrom\n{ signal: [{ name: \"clk\", wave: \"p..\" }] }\n```\n",
        @"code_escape": @"```html\n<a href=\"x\">&amp; 'q'</a>\n```\n\n`inline <b> & code`\n",
        @"code_unclosed": @"```python\nnever closed\n\nmore text\n",
        @"code_tilde": @"~~~ruby\nputs 2\n~~~\n",
        @"math": @"Inline $a+b$ and \\(c\\) and $$d$$ end.\n\n$$\n\\sum_{i=1}^n i\n$$\n\n\\[ e = mc^2 \\]\n",
        @"math_escapes": @"Cost is $5 and $10.\n\n\\$not math\\$\n",
        @"smartypants": @"\"double\" 'single' it's -- dash --- em ... (c) (tm) 1/2 3/4 a--b\n\n`\"in code\"` and \"after\"\n",
        @"frontmatter": @"---\ntitle: My Doc\nauthor: Me\ntags:\n  - a\n  - b\nnested:\n  k: v\n  list: [1, 2]\n---\n\n# Body\n\ntext\n",
        @"frontmatter_dots": @"---\nkey: value\n...\nafter\n",
        @"frontmatter_invalid": @"---\n: : :\n  - [\n---\nbody\n",
        @"frontmatter_scalar": @"---\njust a scalar\n---\nbody\n",
        @"frontmatter_none": @"--\nnot front\n--\n# h\n",
        @"frontmatter_empty": @"---\n---\nx\n",
        @"unicode": @"Café — naïve 日本語 한국어 العربية 😀👍🏽 e\u0301\n\n# 見出し\n",
        @"nul_and_ctl": [NSString stringWithFormat:@"a%cb\tc\r\nd\re\n", 1],
        @"crlf": @"line1\r\nline2\r\n\r\n- a\r\n- b\r\n",
        @"malformed": @"[unclosed(link\n\n**bold\n\n<div>\n\n> \n\n|a|\n",
        @"long_line": [@"word " stringByPaddingToLength:2000 withString:@"word " startingAtIndex:0],
        @"html_entities": @"&copy; &lt; &#169; & AT&T <3\n",
        @"backslash": @"\\* not em \\\\ \\# \\`\n",
        @"hardwrap": @"a\nb\nc\n",
    };
}

static NSArray<NSString *> *MPSortedKeys(NSDictionary *d)
{
    return [d.allKeys sortedArrayUsingSelector:@selector(compare:)];
}


#pragma mark - Observation

static NSDictionary<NSString *, NSString *> *MPObserve(void)
{
    NSMutableDictionary<NSString *, NSString *> *out = [NSMutableDictionary dictionary];
    NSDictionary *corpus = MPCorpus();

    // 1. Body HTML (currentHtml) for the whole corpus under three option profiles.
    for (NSString *profile in @[@"min", @"std", @"all"])
    {
        for (NSString *name in MPSortedKeys(corpus))
        {
            MPRenderingStub *stub = MPStub(profile, corpus[name]);
            MPRenderer *renderer = MPNewRenderer(stub, MPFlags(profile));
            MPRenderPage(renderer, stub);
            out[[NSString stringWithFormat:@"body/%@/%@", profile, name]] = renderer.currentHtml;
        }
    }

    // 2. Whole page (stylesheets, scripts, title) under delegate option sets.
    NSArray *pageMarkdown = @[@"code_python", @"code_cpp", @"code_aliases", @"code_php_deps",
                              @"code_unknown", @"code_mermaid", @"math", @"tasklist", @"plain"];
    NSArray *pageCases = @[
        // name, syntax, mermaid, graphviz, wavedrom, accessory, mathjax, theme, style, flags
        @[@"nosyntax", @NO, @NO, @NO, @NO, @0, @NO, @"Tomorrow", @"Sepia Cocoa", @0],
        @[@"syntax", @YES, @NO, @NO, @NO, @0, @NO, @"Tomorrow", @"Sepia Cocoa", @0],
        @[@"syntax_dark", @YES, @NO, @NO, @NO, @0, @NO, @"Okaidia", @"Clearness Dark", @0],
        @[@"syntax_nostyle", @YES, @NO, @NO, @NO, @0, @NO, @"nosuchtheme", @"nosuchstyle", @0],
        @[@"syntax_nilstyle", @YES, @NO, @NO, @NO, @0, @NO, [NSNull null], [NSNull null], @0],
        @[@"diagrams", @YES, @YES, @YES, @YES, @0, @NO, @"Tomorrow", @"Sepia Cocoa", @0],
        @[@"diagrams_nosyntax", @NO, @YES, @YES, @YES, @0, @NO, @"Tomorrow", @"Sepia Cocoa", @0],
        @[@"mermaid_only", @YES, @YES, @NO, @NO, @0, @NO, @"Tomorrow", @"Sepia Cocoa", @0],
        @[@"graphviz_only", @YES, @NO, @YES, @NO, @0, @NO, @"Tomorrow", @"Sepia Cocoa", @0],
        @[@"wavedrom_only", @YES, @NO, @NO, @YES, @0, @NO, @"Tomorrow", @"Sepia Cocoa", @0],
        @[@"lang_name", @YES, @NO, @NO, @NO, @1, @NO, @"Tomorrow", @"Sepia Cocoa", @0],
        @[@"custom_acc", @YES, @NO, @NO, @NO, @2, @NO, @"Tomorrow", @"Sepia Cocoa", @0],
        @[@"custom_acc_nosyntax", @NO, @NO, @NO, @NO, @2, @NO, @"Tomorrow", @"Sepia Cocoa", @0],
        @[@"mathjax", @NO, @NO, @NO, @NO, @0, @YES, @"Tomorrow", @"Sepia Cocoa", @0],
        @[@"mathjax_syntax", @YES, @YES, @YES, @YES, @1, @YES, @"Tomorrow", @"Sepia Cocoa", @0],
        @[@"tasklist", @NO, @NO, @NO, @NO, @0, @NO, @"Tomorrow", @"Sepia Cocoa", @(kTaskList)],
        @[@"linenumbers", @YES, @NO, @NO, @NO, @0, @NO, @"Tomorrow", @"Sepia Cocoa",
          @(kLineNumbers)],
        @[@"everything", @YES, @YES, @YES, @YES, @1, @YES, @"Okaidia", @"GitHub Tomorrow",
          @(kTaskList | kLineNumbers)],
    ];
    for (NSArray *c in pageCases)
    {
        for (NSString *mdName in pageMarkdown)
        {
            MPRenderingStub *stub = MPStub(@"std", corpus[mdName]);
            stub.syntaxHighlighting = [c[1] boolValue];
            stub.mermaid = [c[2] boolValue];
            stub.graphviz = [c[3] boolValue];
            stub.wavedrom = [c[4] boolValue];
            stub.accessory = (MPCodeBlockAccessoryType)[c[5] unsignedIntegerValue];
            stub.mathJax = [c[6] boolValue];
            stub.themeName = c[7] == [NSNull null] ? nil : c[7];
            stub.styleName = c[8] == [NSNull null] ? nil : c[8];
            MPRenderer *renderer = MPNewRenderer(stub, [c[9] intValue]);
            NSString *page = MPRenderPage(renderer, stub);
            out[[NSString stringWithFormat:@"page/%@/%@", c[0], mdName]] = MPNormalize(page);
        }
    }

    // Titles: nil, empty, markup.
    for (NSString *title in @[@"<nil>", @"", @"Plain", @"A & B <i>"])
    {
        MPRenderingStub *stub = MPStub(@"std", @"# t\n");
        stub.title = [title isEqualToString:@"<nil>"] ? nil : title;
        MPRenderer *renderer = MPNewRenderer(stub, 0);
        out[[NSString stringWithFormat:@"title/%@", title]] = MPNormalize(MPRenderPage(renderer, stub));
    }

    // 3. Export (embedded assets are summarised by length and SHA-256).
    NSArray *exportMarkdown = @[@"code_python", @"code_php_deps", @"math", @"code_mermaid", @"plain"];
    for (NSString *mdName in exportMarkdown)
    {
        for (NSNumber *styles in @[@NO, @YES])
        {
            for (NSNumber *highlighting in @[@NO, @YES])
            {
                for (NSNumber *math in @[@NO, @YES])
                {
                    for (NSNumber *diagrams in @[@NO, @YES])
                    {
                        MPRenderingStub *stub = MPStub(@"std", corpus[mdName]);
                        stub.mathJax = math.boolValue;
                        stub.mermaid = diagrams.boolValue;
                        stub.graphviz = diagrams.boolValue;
                        stub.wavedrom = diagrams.boolValue;
                        MPRenderer *renderer = MPNewRenderer(stub, 0);
                        MPRenderPage(renderer, stub);
                        NSString *html = [renderer HTMLForExportWithStyles:styles.boolValue
                                                              highlighting:highlighting.boolValue];
                        NSString *key = [NSString stringWithFormat:@"export/%@/s%@h%@m%@d%@", mdName,
                                         styles, highlighting, math, diagrams];
                        out[key] = (styles.boolValue || highlighting.boolValue || math.boolValue)
                            ? MPDigest(html, styles.boolValue) : MPNormalize(html);
                    }
                }
            }
        }
    }
    {
        MPRenderingStub *stub = MPStub(@"std", @"x");
        stub.title = nil;
        MPRenderer *renderer = MPNewRenderer(stub, 0);
        out[@"export/nil_title_unparsed"] = MPNormalize([renderer HTMLForExportWithStyles:NO highlighting:NO]);
    }

    // 4. Rendering before any parse, initial state.
    {
        MPRenderingStub *stub = MPStub(@"std", @"# never parsed\n");
        MPRenderer *renderer = MPNewRenderer(stub, 0);
        out[@"initial/currentHtml"] = [NSString stringWithFormat:@"[%@]", renderer.currentHtml];
        [renderer render];
        out[@"initial/render"] = MPNormalize(stub.output);
        out[@"initial/rendererFlags"] = [NSString stringWithFormat:@"%d", renderer.rendererFlags];
    }

    // 5. Preference-change detection.
    {
        MPRenderingStub *stub = MPStub(@"min", @"a -- \"b\"\n\n[TOC]\n\n# H\n");
        MPRenderer *renderer = MPNewRenderer(stub, 0);
        NSMutableArray *log = [NSMutableArray array];
        void (^note)(NSString *) = ^(NSString *what) {
            [log addObject:[NSString stringWithFormat:@"%@ | outputs=%lu | html=%@", what,
                            (unsigned long)stub.outputCount, renderer.currentHtml]];
        };
        [renderer parseIfPreferencesChanged];
        [renderer renderIfPreferencesChanged];
        note(@"fresh, nothing changed");

        MPRenderPage(renderer, stub);
        note(@"after first render");
        [renderer parseIfPreferencesChanged];
        [renderer renderIfPreferencesChanged];
        note(@"unchanged");

        stub.smartyPants = YES;
        [renderer parseIfPreferencesChanged];
        note(@"smartypants on (parse only)");
        [renderer renderIfPreferencesChanged];
        note(@"smartypants on (render check)");

        stub.toc = YES;
        [renderer parseIfPreferencesChanged];
        note(@"toc on");
        stub.extensions = kStdExtensions;
        [renderer parseIfPreferencesChanged];
        note(@"extensions");
        stub.frontMatter = YES;
        [renderer parseIfPreferencesChanged];
        note(@"front matter");
        [renderer parseIfPreferencesChanged];
        note(@"front matter unchanged");

        NSArray<NSArray *> *renderChanges = @[
            @[@"syntax", ^{ stub.syntaxHighlighting = YES; }],
            @[@"mermaid", ^{ stub.mermaid = YES; }],
            @[@"graphviz", ^{ stub.graphviz = YES; }],
            @[@"wavedrom", ^{ stub.wavedrom = YES; }],
            @[@"theme", ^{ stub.themeName = @"Okaidia"; }],
            @[@"theme nil", ^{ stub.themeName = nil; }],
            @[@"theme nil again", ^{ stub.themeName = nil; }],
            @[@"style", ^{ stub.styleName = @"Clearness"; }],
            @[@"style nil", ^{ stub.styleName = nil; }],
            @[@"accessory", ^{ stub.accessory = MPCodeBlockAccessoryLanguageName; }],
            @[@"mathjax (not checked)", ^{ stub.mathJax = YES; }],
        ];
        for (NSArray *change in renderChanges)
        {
            void (^apply)(void) = change[1];
            apply();
            [renderer renderIfPreferencesChanged];
            [renderer renderIfPreferencesChanged];
            note([NSString stringWithFormat:@"render check: %@", change[0]]);
        }
        out[@"prefs/log"] = [log componentsJoinedByString:@"\n"];
    }

    // 6. Repeated and overlapping renders: the last request wins, languages reset.
    {
        MPRenderingStub *stub = MPStub(@"std", @"```python\nx\n```\n");
        stub.syntaxHighlighting = YES;
        MPRenderer *renderer = MPNewRenderer(stub, 0);
        NSString *first = MPNormalize(MPRenderPage(renderer, stub));
        stub.markdown = @"```ruby\nx\n```\n";
        NSString *second = MPNormalize(MPRenderPage(renderer, stub));
        stub.markdown = @"no code\n";
        NSString *third = MPNormalize(MPRenderPage(renderer, stub));
        out[@"sequence/first"] = first;
        out[@"sequence/second"] = second;
        out[@"sequence/third"] = third;

        NSUInteger before = stub.outputCount;
        stub.markdown = @"# burst\n";
        [renderer parseAndRenderNow];
        [renderer parseAndRenderNow];
        [renderer parseAndRenderNow];
        MPWait(^BOOL{ return stub.outputCount > before; });
        NSDate *settle = [NSDate dateWithTimeIntervalSinceNow:0.5];
        while ([settle timeIntervalSinceNow] > 0)
        {
            [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode
                                     beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
        }
        out[@"sequence/burst_outputs_at_least_one"] = stub.outputCount > before ? @"yes" : @"no";

        // parseAndRenderLater renders too.
        before = stub.outputCount;
        stub.markdown = @"# later\n";
        [renderer parseAndRenderLater];
        MPWait(^BOOL{ return stub.outputCount > before; });
        out[@"sequence/later"] = renderer.currentHtml;
    }

    return out;
}


#pragma mark - Tests

@interface MPSwiftPortRenderingTests : XCTestCase
@end

@implementation MPSwiftPortRenderingTests

- (void)testRendererMatchesOriginalObjectiveCOutput
{
    NSDictionary<NSString *, NSString *> *observed = MPObserve();

    NSString *recordPath = [NSProcessInfo processInfo].environment[@"MP_RENDER_ORACLE_OUT"];
    if (recordPath.length)
    {
        NSData *json = [NSJSONSerialization dataWithJSONObject:observed
                                                       options:NSJSONWritingSortedKeys | NSJSONWritingPrettyPrinted
                                                         error:NULL];
        [json writeToFile:recordPath atomically:YES];
        return;
    }

    NSDictionary<NSString *, NSString *> *golden = MPRenderingGolden();
    XCTAssertEqual(observed.count, golden.count);
    for (NSString *key in MPSortedKeys(golden))
    {
        NSString *actual = observed[key];
        XCTAssertNotNil(actual, @"%@ was not produced", key);
        XCTAssertEqualObjects(actual, golden[key], @"%@", key);
    }
    for (NSString *key in MPSortedKeys(observed))
        XCTAssertNotNil(golden[key], @"%@ is not in the golden set", key);
}

- (void)testCodeBlockAccessoryEnumValues
{
    XCTAssertEqual((NSUInteger)MPCodeBlockAccessoryNone, 0u);
    XCTAssertEqual((NSUInteger)MPCodeBlockAccessoryLanguageName, 1u);
    XCTAssertEqual((NSUInteger)MPCodeBlockAccessoryCustom, 2u);
}

- (void)testRendererFlagsRoundTripAndObjectiveCProtocolConformance
{
    MPRenderingStub *stub = [[MPRenderingStub alloc] init];
    MPRenderer *renderer = [[MPRenderer alloc] init];
    XCTAssertEqual(renderer.rendererFlags, 0);
    renderer.rendererFlags = 0x70;
    XCTAssertEqual(renderer.rendererFlags, 0x70);
    renderer.dataSource = stub;
    renderer.delegate = stub;
    XCTAssertEqual((id)renderer.dataSource, (id)stub);
    XCTAssertEqual((id)renderer.delegate, (id)stub);
    XCTAssertEqualObjects(renderer.currentHtml, @"");
    XCTAssertTrue([renderer respondsToSelector:@selector(parseAndRenderNow)]);
    XCTAssertTrue([renderer respondsToSelector:@selector(parseAndRenderLater)]);
    XCTAssertTrue([renderer respondsToSelector:@selector(parseIfPreferencesChanged)]);
    XCTAssertTrue([renderer respondsToSelector:@selector(renderIfPreferencesChanged)]);
    XCTAssertTrue([renderer respondsToSelector:@selector(render)]);
    XCTAssertTrue([renderer respondsToSelector:
                   @selector(HTMLForExportWithStyles:highlighting:)]);
}

- (void)testDelegateIsHeldWeakly
{
    MPRenderer *renderer = [[MPRenderer alloc] init];
    @autoreleasepool
    {
        MPRenderingStub *stub = [[MPRenderingStub alloc] init];
        renderer.delegate = stub;
        renderer.dataSource = stub;
    }
    XCTAssertNil(renderer.delegate);
    XCTAssertNil(renderer.dataSource);
}

@end
