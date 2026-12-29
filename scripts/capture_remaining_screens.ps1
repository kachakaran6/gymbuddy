# Capture remaining screens with DemoMode
$device = "3086027538000H5"
$outputDir = "K:\gymbuddy\playstore_screenshots"

function Apply-DemoMode {
    adb -s $device shell settings put global sysui_demo_allowed 1 2>&1 | Out-Null
    adb -s $device shell am broadcast -a com.android.systemui.demo -e command enter 2>&1 | Out-Null
    adb -s $device shell am broadcast -a com.android.systemui.demo -e command clock -e hhmm 1200 2>&1 | Out-Null
    adb -s $device shell am broadcast -a com.android.systemui.demo -e command battery -e level 100 -e plugged false 2>&1 | Out-Null
    adb -s $device shell am broadcast -a com.android.systemui.demo -e command network -e wifi show -e level 4 2>&1 | Out-Null
    adb -s $device shell am broadcast -a com.android.systemui.demo -e command notifications -e visible false 2>&1 | Out-Null
}

function Snap-Screen($filename) {
    Apply-DemoMode
    Start-Sleep -Milliseconds 400
    $remotePath = "/sdcard/$filename"
    $localPath = Join-Path $outputDir $filename
    adb -s $device shell screencap -p $remotePath
    adb -s $device pull $remotePath $localPath 2>&1 | Out-Null
    Write-Host "Captured: $filename"
}

function Tap($x, $y, $delay = 800) {
    adb -s $device shell input tap $x $y
    Start-Sleep -Milliseconds $delay
}

function Key-Back($delay = 700) {
    adb -s $device shell input keyevent 4
    Start-Sleep -Milliseconds $delay
}

function Swipe-Up($delay = 800) {
    adb -s $device shell input swipe 540 1800 540 600 400
    Start-Sleep -Milliseconds $delay
}

function Swipe-Down($delay = 800) {
    adb -s $device shell input swipe 540 600 540 1800 400
    Start-Sleep -Milliseconds $delay
}

Write-Host "Capturing remaining Play Store screens..."

# 1. Back to Home
Key-Back 600
Tap 140 2220 800
Swipe-Down 600
Swipe-Down 600

# 2. Achievements & Badges
Tap 970 170 800
Tap 500 1710 1000
Snap-Screen "Achievements_Badges.png"
Key-Back 700

# 3. Gym Tools: One Rep Max (1RM)
Tap 970 170 800
Tap 500 1485 1000
Tap 540 750 900
Snap-Screen "One_Rep_Max_Calculator.png"
Key-Back 700

# 4. Strength Score (DOTS / Wilks)
Swipe-Up 800
Tap 540 2100 900
Snap-Screen "Strength_Score_Calculator.png"
Key-Back 700
Key-Back 700

# 5. Quick Workout Routines / Templates
Swipe-Down 600
Swipe-Down 600
Swipe-Up 800
# Tap "View all" next to Quick Workout Routines (around 950, 480 or similar)
# Or tap "Templates" from catalog
# Let's tap "START WORKOUT" or "View all"
Tap 920 450 1000
Snap-Screen "Workout_Templates.png"
Key-Back 700

# 6. Exercise Detail (Bench Press)
Tap 140 2220 600
Swipe-Down 600
Swipe-Down 600
# Tap EXERCISES button at (725, 1550)
Tap 725 1550 1000
# Inside Exercise Library, tap Bench Press
Tap 540 600 1000
Snap-Screen "Exercise_Detail_BenchPress.png"
Key-Back 700
Key-Back 700

# 7. Consistency Calendar with Demo Mode
Tap 750 2220 800
Snap-Screen "Consistency_Calendar.png"

# 8. Settings Screen with Demo Mode
Tap 960 2220 800
Swipe-Down 600
Swipe-Down 600
Snap-Screen "Settings_Screen.png"

# 9. Return to Home clean
Tap 140 2220 800
Swipe-Down 600
Swipe-Down 600
Snap-Screen "Home_Dashboard.png"

Write-Host "Remaining screens captured successfully!"
