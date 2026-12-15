# Android 功能对照与验收清单

[固定版本](https://codeberg.org/readeck/readeck-android/src/commit/e0b8310cb006097ff93a388bb39bca6b33fb69a1) 对应 [android.rev](android.rev)。以下类名在 app/src/main/java/com/mydeck/app 下检索。右栏是 HarmonyOS 目标行为与验收条件，未记录验证结果的条目不能计为已通过。

|编号|Android 源码入口|HarmonyOS 对应行为与验收条件|
|---|---|---|
|A01|WelcomeScreen、AccountSettingsScreen、ReadeckHttpPolicyInterceptor|首次引导和账户页输入服务器，校验地址、子路径、系统证书、服务器信息和用户资料。对齐 Stable 的 HTTPS 策略|
|A02|OAuthAuthorizationCodeUseCase、PkceUtil、OAuthCallbackRepository|注册客户端，浏览器授权，应用回跳，校验 state 和 PKCE，处理拒绝、重复回跳和交换失败|
|A03|DeviceAuthorizationScreen、OAuthDeviceAuthorizationUseCase|设备码登录，打开验证页，轮询、超时和取消|
|A04|TokenManager、CredentialStorage、AuthInterceptor|安全保存凭据，冷启动恢复，刷新和撤销，失效提示，退出清理，日志不含凭据|
|A05|HttpUrlMigrationScreen、LegacyEncryptedStore|旧版 HTTP 迁移和 Android KeyStore 迁移只适用于 Android 旧安装，原生新安装需给出 HTTPS 引导|
|B01|AppShell、AppDrawerContent、AppNavigationRailContent|手机竖横屏、平板竖横屏导航，抽屉或侧栏，返回保留列表位置|
|B02|DrawerPreset、BookmarkCounts|未归档、归档、收藏、文章、视频、图片、高亮视图，状态计数随操作更新|
|B03|BookmarkCard、LayoutMode、BookmarkListScreen|网格、拼贴、紧凑模式，缩略图、来源图标、阅读进度、离线标记、空列表和下拉刷新|
|B04|SortOption|添加、发布、标题、站名、阅读时长、上次打开各支持正逆序，区分从未打开|
|B05|FilterBar、FilterBottomSheet、FilterFormState|搜索，按标题、作者、站点、标签、日期、类型、阅读进度、收藏、归档、已下载、有标签、错误筛选，重置|
|B06|FilterFormState、BookmarkDao|时长及字数范围、缺失值开关，与其他条件组合|
|B07|SwipeableCardContainer、SwipeConfig|可关闭侧滑，可分别指定左右归档、删除、收藏或无操作|
|B08|BookmarkListViewModel、BookmarkDetailViewModel|单项收藏、归档、已读及各自逆操作，删除和撤销，列表和详情保持一致|
|B09|BookmarkListViewModel|长按多选、全选、取消选择，批量收藏、归档、加标签、离线固定及取消、删除，支持回退|
|B10|LabelsBottomSheet、LabelSearchSettingsViewModel、BookmarkLabelsEditorSheet|书签增删标签，标签检索、多标签过滤、全局改名和删除，保留检索偏好|
|B11|CollectionsScreen、CollectionEditorSheet、CollectionFilterAdapter|将筛选保存为集合，列出、选择、清除、改名、编辑规则、确认删除，按名称或日期排序，跨端同步|
|B12|BookmarkDetailsDialog、BookmarkMetadataEditorDialog、BookmarkMetadataUpdate|查看详情，编辑标题、简介、站名、作者、发布日期、语言和文字方向，重新加载确认保存|
|C01|AddBookmarkSheet、SaveBookmarkUseCase|应用内新增链接，处理输入错误、标签、提交状态和失败重试|
|C02|ShareActivity、SharedText|系统接收纯文本，从冷启动和运行态提取网址，底部面板、默认标签、倒计时和取消|
|C03|QueuedAddsSheet、DrainQueuedAddsWorker、QueuedBookmarkAddDao|离线新增持久化，待发送列表，联网自动补发、手工重试，验证重启及重复发送|
|C04|ShareBookmarkChooser、BookmarkShareFormatter|向系统分享网址或标题加网址，支持外部浏览器|
|D01|BookmarkDetailScreen、ContentMode、BookmarkDetailWebViews|正文、原站、照片、视频切换，保留正文结构、媒体和链接，原站不得继承服务器凭据|
|D02|ImageGalleryOverlay、LongPressContextMenuDialog、WebViewIntrapageLinkBridge|图集全屏缩放和翻页，图片、链接和页内锚点长按菜单，页内定位|
|D03|ReaderSettingsBottomSheet、TypographySettings、ReaderThemeCss|字体、字号、行距、栏宽、阅读配色及高对比度，重启后保持|
|D04|ReaderPageTurnController、PagedProgressLane、PagedGestureHintOverlay|滚动或分页，手势提示和重播、翻页、音量键、页进度，旋转后恢复位置|
|D05|AutoScrollControlBar、AutoScrollSpeed|可调节自动滚动、暂停、恢复和到达文末停止|
|D06|ArticleSearchBar、WebViewSearchBridge|文内查找、标亮、总数、上一处和下一处、退出搜索|
|D07|ReaderActionFooter、ReaderEndOfArticleMarker、BookmarkDetailViewModel|进度上报和恢复、文末标记及标签、归档后关闭、启动续读|
|D08|AnnotationDto、AnnotationEditSheet、WebViewSelectionScopeBridge|选区起止选择器及偏移创建高亮，颜色和笔记增改，删除，跨端验证多段及中文选区|
|D09|AnnotationsBottomSheet、AnnotationHtmlEnricher|文章高亮列表、点击定位、正文回显，离线重开仍与缓存一致|
|D10|HighlightsScreen、HighlightsViewModel|全局按文章分组，切换检索范围、颜色和有无笔记过滤、排序，局部缓存提示、刷新重试|
|E01|BookmarkMetadataSyncCoordinator、FullSyncUseCase、MultipartSyncParser|首次全量、增量、远端删除对账、批量 multipart，同步中断后恢复|
|E02|PendingActionDao、ActionSyncWorker、ActionPayloads|离线修改标志、进度、标签及元数据，重启后回放，冲突和失败可见|
|E03|LoadContentPackageUseCase、ContentPackageManager、OfflineContentPathHandler|正文和图片资源本地化，手工固定及取消，断网冷启动可读，无内容时提示|
|E04|OfflinePolicyEvaluator、ContentSyncPolicy、DateRangeContentSyncWorker|按容量、最近 N 篇、日期窗口自动下载，可纳入归档，图片容量上限及清退|
|E05|WorkManagerSyncScheduler、ConnectivityMonitorImpl、OfflineContentForegroundInfo|手工或周期同步，Wi-Fi 和省电限制、手动覆盖、前台进度和通知|
|E06|SyncSettingsScreen、SyncSettingsViewModel|同步时间、下一次运行、等待原因、离线计数、存储占用、确认清理|
|F01|AppearanceSettingsScreen、AppColorSchemes|跟随系统或明暗主题，纸色、棕褐、纯黑，高对比度，中文适配|
|F02|ReadingSettingsScreen、BookmarksSettingsScreen|常亮、全屏、内部浏览器、可用字体、翻页、续读、添加按钮、来源图标、侧滑和分享默认值|
|F03|UserGuideIndexScreen、UserGuideSectionScreen、GuideSequentialNavigation|内置指南目录、章节和顺序阅读|
|F04|WhatsNewSheet、WhatsNewHistoryScreen、WelcomeGuideNudgeDialog|版本更新提示、历史版本说明和指南入口|
|F05|AboutScreen、FontLicensesScreen、OpenSourceLibrariesScreen|关于、版本、字体和依赖许可、GPL 源码入口|
|F06|LogViewScreen、FileLoggerTree、BookmarkDebugExporter|提取错误，脱敏诊断导出，日志保留、刷新、清空、保存和主动分享，禁用自动上传|

## 当前覆盖程度

各编号实现、缺口与实测结果见[开发检查点](STATUS.md)。

## 复核与维护

本次按 [迁移工作流](https://github.com/openharmonyinsight/openharmony-skills/tree/5ae988cab6fdb8d75ac8add21e01e32dca2b1022/skills/android-to-harmonyos-migration-workflow) 审查并在本地安装到 .tools/skills 下。仅运行已逐行检查的 analyze.py，使用标准库读取源码并输出 [结构报告](android-analysis.json)。共扫描主源码 274 个 Kotlin 文件，脚本统计 47,609 行，正则仅识别两个 Activity。表中另据 Compose、状态模型、数据库和后台任务补查。报告中的复杂度是启发式评分。技能源码未附入发布包。

从项目根目录运行下列命令。在线检查仅请求上游 HEAD，离线检查读取本地 .upstream。加 -FailOnChange 后发现更新会以非零状态结束，网络失败也会报错。

~~~powershell
pwsh -File scripts/track.ps1 -FailOnChange
pwsh -File scripts/track.ps1 -Offline
python -I -X utf8 .tools/skills/android-to-harmonyos-migration-workflow/scripts/analyze.py .upstream/app/src/main -o docs/android-analysis.json
~~~

升级时先在独立检出中比较两个提交的 CHANGELOG、AndroidManifest、ReadeckApi、DTO、数据库、同步任务、导航、界面和测试。按上表编号增补差异，复查授权和缓存迁移，使用隔离服务跑回归并在手机和平板复核界面。确认后同步更新 android.rev、结构报告、对照表和验证记录。检查脚本不会自动合并或更改版本。

