platform :osx, "11.0"

source 'https://github.com/MacDownApp/cocoapods-specs.git'  # Patched libraries.
source 'https://cdn.cocoapods.org/'

project 'MacDown.xcodeproj'

inhibit_all_warnings!

post_install do |installer|
  # Apply local fixes to hoedown (fences/lists interrupting paragraphs, no
  # link references inside fenced code). Idempotent: -N skips if applied.
  hoedown_dir = File.join(installer.sandbox.root.to_s, 'hoedown')
  patch_file = File.expand_path('Tools/patches/hoedown-gfm-fixes.patch', __dir__)
  system('chmod', '-R', 'u+w', hoedown_dir)
  system("patch -N -s -p1 -d '#{hoedown_dir}' < '#{patch_file}'")
  # Support both Intel and Apple Silicon architectures
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      config.build_settings['MACOSX_DEPLOYMENT_TARGET'] = '11.0'
      # Ensure both x86_64 and arm64 are supported
      config.build_settings['ARCHS'] = '$(ARCHS_STANDARD)'
      config.build_settings['VALID_ARCHS'] = 'x86_64 arm64'
    end
  end
end

target "MacDown" do
  pod 'handlebars-objc', '~> 1.4'
  pod 'hoedown', '~> 3.0.7', :inhibit_warnings => false
  pod 'JJPluralForm', '~> 2.1'
  pod 'LibYAML', '~> 0.1'
  pod 'M13OrderedDictionary', '~> 1.1'
  pod 'MASPreferences', '~> 1.3'
  # Sparkle disabled: 1.18 is x86_64 only, 2.x requires macOS 10.13+
  # TODO: Update deployment target or add arm64-compatible Sparkle build

  pod 'PAPreferences', '~> 0.5'
end

target "MacDownTests" do
  pod 'PAPreferences', '~> 0.5'
end

target "macdown-cmd" do
  pod 'GBCli', '~> 1.1'
end
