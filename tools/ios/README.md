# 百鬼保齡球送 TestFlight

打包在 GitHub 的雲端 Mac 上跑，流程在 `.github/workflows/ios.yml`。下面三件要登入 Apple 或碰到金鑰，只有多米能做，第一次做完以後就不用再做。

## 一、登記 App ID

1. 開 https://developer.apple.com/account/resources/identifiers/list ，按「+」，選 App IDs、App。
2. Description 填 `Yokai Bowling`。
3. Bundle ID 選 Explicit，填 `org.domyweb.yokaibowling`。送出第一版之後不能改。
4. Capabilities 不用勾，Continue、Register。

## 二、在 App Store Connect 建 app 記錄

1. 開 https://appstoreconnect.apple.com/apps ，按「+」、New App，勾 iOS。
2. Name 填 `百鬼保齡球`，被用掉了就換一個，上架前還能改。
3. Primary Language 選 Chinese (Traditional)，Bundle ID 選 `org.domyweb.yokaibowling`。
4. SKU 填 `yokai-bowling-ios`，User Access 選 Full Access，Create。

## 三、放六個 secrets

在終端機跑 `bash .secrets/put_secrets.sh`。腳本不進版本庫，畫面只印名稱和成敗。

要放的是 `APPLE_DIST_P12_BASE64`、`APPLE_DIST_P12_PASSWORD`、`APPLE_TEAM_ID`、`ASC_KEY_P8_BASE64`、`ASC_KEY_ID`、`ASC_ISSUER_ID`。

## 之後每出一版

1. 改 `testflight_notes.txt` 的測試說明，提交。
2. 跑 `bash tools/ios/publish.sh "這版改了什麼" tf-1`。標籤下一版用 tf-2，不能重複。不帶標籤就只更新公開 repo，不會送 TestFlight。

不要直接 `git push` 到公開 repo，完整歷史裡有原圖和交接紀錄。直接推會被 `.githooks/pre-push` 擋下。

版號在 `export_presets.cfg` 的 `short_version`。圖示用 `tools/make_icon.gd` 重拍。
