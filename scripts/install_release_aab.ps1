$bundleTool = "C:\Users\karan\.gradle\caches\modules-2\files-2.1\com.android.tools.build\bundletool\1.18.3\8d7bee8e57a4158a872ed99190a60a498c2adc8d\bundletool-1.18.3.jar"
$bundle = "C:\Users\karan\gymbuddy_releases\app-release-15.aab"
$apks = "C:\Users\karan\gymbuddy_releases\app-15.apks"

if (Test-Path $apks) {
    Remove-Item -Force $apks
}

Write-Host "Extracting universal APK from release AAB..."
java -jar $bundleTool build-apks --bundle=$bundle --output=$apks --mode=universal
Write-Host "Done building apks. Extracting universal.apk..."

# apks is actually a zip file!
$extractDir = "C:\Users\karan\gymbuddy_releases\extracted"
if (Test-Path $extractDir) {
    Remove-Item -Recurse -Force $extractDir
}
Expand-Archive -Path $apks -DestinationPath $extractDir
$apkFile = Join-Path $extractDir "universal.apk"
Write-Host "Extracted APK: $apkFile"
Get-Item $apkFile | Select-Object Name, Length

Write-Host "Installing release APK to device..."
adb -s 3086027538000H5 install -r $apkFile
Write-Host "Install finished!"
