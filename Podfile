platform :ios, '26.0'
project 'Spotify.xcodeproj'
workspace 'Spotify.xcworkspace'

target 'Spotify' do
  pod 'AFNetworking/NSURLSession', '4.0.1'
  pod 'YYModel', '1.0.4'
  pod 'SDWebImage', '5.21.7'
end

post_install do |installer|
  sources = installer.sandbox.pod_dir('AFNetworking') + 'AFNetworking'
  sources.glob('*.{h,m}').each do |path|
    source = path.read
    patched = source.gsub(/^#import <netinet6\/in6[.]h>\r?\n/, '')
    next if source == patched

    mode = path.stat.mode & 0o777
    begin
      path.chmod(mode | 0o200)
      path.write(patched)
    ensure
      path.chmod(mode)
    end
  end
end
