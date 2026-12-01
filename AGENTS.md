# Spotify

学习用的 Spotify 仿写 App，只在自己电脑和手机上用，不上架。目标：在往届学长项目（dustPyrotechnic/spotify--clone、tommywutong/NLSpotify）的基础上做得更多、更扎实，见 docs/ROADMAP.md。

- 技术：Objective-C + UIKit，纯代码布局（Auto Layout），最低 iOS 26，不用 Storyboard。
- 工程由 XcodeGen 生成：新增文件后运行 `xcodegen generate`，不要手改 project.pbxproj。
- 界面：直接照搬 Spotify iOS 的布局、深色配色（#121212）和绿色强调色（#1DB954），不自创风格；颜色、字体、间距只从 `Spotify/Theme/` 里取，不在各处写死。
- Tab 栏用 iOS 26 原生 `UITabBarController` + `UITab`；迷你播放条用 `bottomAccessory`（`UITabAccessory`），液态玻璃效果交给系统。
- 音源：网易云 api-enhanced，本机运行在 http://localhost:3000；登录 cookie 只放本机（Keychain），不提交；不用"解灰"功能。
- 网易云返回的封面/音频链接是 http，使用前替换成 https。启动接口：`cd ~/Developer/ncm-api/node_modules/@neteasecloudmusicapienhanced/api && node app.js`
- 结构：View / Controller / Service / Repository。Controller 不直接调网络、数据库或 AVPlayer；全 App 只有一个 PlaybackService 管播放。单个文件超过 500 行就拆。

技术栈（用到时再通过 CocoaPods 加，不要一次全装，装了就要用）：
- Masonry（布局）、SDWebImage（图片缓存）、AFNetworking（网络，只在 APIClient 里用）、YYModel（JSON 转模型）、WCDB.objc 2.1.16（本地数据库）。
- 已知坑：WCDB 1.x 在 Xcode 26 编译不过，必须用 2.1.16；AFNetworking 4.0.1 需要在 Podfile 的 post_install 里删掉 `#import <netinet6/in6.h>`。
- 加 Pods 后改用 `.xcworkspace`，并把 Pods 配置写进 project.yml 流程。

项目亮点：按 docs/ROADMAP.md 的阶段做，不要提前做后面阶段的东西。

测试：
- 有逻辑的代码（解析、队列、缓存、Repository）都要在 `SpotifyTests/` 里写至少一个 XCTest；纯 UI 不强制。
- 测试命令：`DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Spotify.xcodeproj -scheme Spotify -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO -quiet`（模拟器名按 `xcrun simctl list devices` 实际有的改）

工作方式：
- 每次只做我说的那一件事；先说要改哪些文件，再动手。
- 我指出问题就直接改代码，不要用写文档代替。
- 编译报错同一个问题最多试 2 次，不行就停下告诉我。
- 不开子 agent、不生成图片、不加我没要求的功能。
- 任务结束时只更新 TODO.md：做完了什么、下一步是什么，几行即可。

省 token（重要）：
- 默认不开模拟器、不截图；改完编译通过就停，界面由我看了再反馈。只有动画、转场这类看代码判断不了的，才允许截 1–2 张，截完就停。
- 小改动（颜色、间距、文字、布局微调）只编译一次，不跑测试；改了逻辑才跑测试，且只在最后跑一次。
- 编译用 `-quiet`，只看报错部分，不要把完整输出读进来。
- 先一次性读完需要的几个文件再动手，命令能合并就合并成一条，不要一条一条试。

Git：
- 每完成一个能编译通过的小功能就提交一次，用 Conventional Commits，例如 `feat(player): add mini player accessory`、`fix(player): ...`、`test(lyric): ...`。
- 在 main 上小步提交即可；未经我同意不 push、不改历史。
- 不提交 cookie、密钥、token、Pods、build、DerivedData、xcuserdata、.DS_Store。

编译检查：
`DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Spotify.xcodeproj -scheme Spotify -sdk iphonesimulator build CODE_SIGNING_ALLOWED=NO -quiet`
