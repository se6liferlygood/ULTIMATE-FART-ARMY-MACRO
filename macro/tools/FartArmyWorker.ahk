#Requires AutoHotkey v2.0.18+
#SingleInstance Force

ahkExist(ahkFile) {
    prevDetectHiddenWindows := A_DetectHiddenWindows, prevTitleMatchMode := A_TitleMatchMode
    DetectHiddenWindows(true), SetTitleMatchMode(2) ;2 is default
    exists := WinExist(ahkFile " ahk_class AutoHotkey")
    DetectHiddenWindows(prevDetectHiddenWindows), SetTitleMatchMode(prevTitleMatchMode)
    return exists
}

CoordMode("ToolTip","Screen")

delay := 250

shouldIkillMyself() {
    if(!ahkExist("FARTSPLOIT.ahk")) {
        Exit()
    }
}

_drives() {
    arr := []
    loop parse DriveGetList() {
        arr.Push(A_LoopField ":\*")
    }
    return arr
}
searchForLogsFolder() { ;breadth first search starting from multiple paths where roblox logs is likely to be
    static ignore := Map(
        SubStr(A_AppData,1,-8) "\Local",1,
        "C:\Users",1,
        "C:\Windows",1
    )
    static previousLogLocations := Map()
    while(!ProcessExist("RobloxPlayerBeta.exe") || !WinExist("Roblox")) {
        shouldIkillMyself()
        Sleep 500
    }
    for logPath in previousLogLocations {
        loop files logPath "\*.log" {
            if(InStr(A_LoopFilePath,"_Player_")) {
                try {
                    FileDelete(A_LoopFilePath)
                } catch {
                    try {
                        code := Random()
                        FileAppend("",code)
                        FileDelete(code)
                        return logPath
                    }
                }
            }
        }
    }
    queue := [SubStr(A_AppData,1,-7) "Local\*","C:\Users\*",_drives()*]
    while queue.Length {
        nextQueue := []
        loop queue.Length {
            try {

                loop files queue[A_Index], "D" {
                    try {

                        if(SubStr(A_LoopFilePath,-7)=="\Roblox") {
                            logPath := A_LoopFilePath "\logs"
                            if(DirExist(logPath)) {
                                loop files logPath "\*.log" {
                                    if(InStr(A_LoopFilePath,"_Player_")) {
                                        try {
                                            FileDelete(A_LoopFilePath)
                                        } catch {
                                            try {
                                                code := Random()
                                                FileAppend("",code)
                                                FileDelete(code)
                                                previousLogLocations.Set(logPath,1)
                                                return logPath
                                            }
                                        }
                                    }
                                }
                            }
                        } else if(!ignore.Has(A_LoopFilePath)) {
                            nextQueue.Push(A_LoopFilePath "\*")
                        }

                    }
                }
            }

        }
        queue := nextQueue
    }
    return ""
}

global ignoreLog := Map()
getLogFilePath() {
    static logFolder := searchForLogsFolder()
    global ignoreLog
    shouldIkillMyself()
    lastEdited := ""
    lastEdit := 1E1000
    now := A_Now
    loop files logFolder "\*.log" {
        if(InStr(A_LoopFileName,"_Player_")) {
            try {
                FileDelete(A_LoopFilePath)
                if(ignoreLog.Has(A_LoopFilePath)) {
                    ignoreLog.Delete(A_LoopFilePath)
                }
            } catch {
                if(!ignoreLog.Has(A_LoopFilePath)) {
                    diff := DateDiff(now,FileGetTime(A_LoopFilePath,"M"),"Seconds")
                    if(diff < lastEdit) {
                        lastEdit := diff
                        lastEdited := A_LoopFilePath
                    }
                }
            }
        }
    }
    if(logFolder=="" || lastEdit=="" || !ProcessExist("RobloxPlayerBeta.exe")) {
        logFolder := searchForLogsFolder()
    }
    return lastEdited
}

placeID := ""
jobID := ""
while true {
    path := getLogFilePath()
    while path="" {
        Sleep delay
        path := getLogFilePath()
    }
    current := 0
    size := FileGetSize(path)
    update := false
    joined := false
    reader:
    loop read path {
        current += StrLen(A_LoopReadLine)+2
        if(InStr(A_LoopReadLine,"[FLog::Output] ! Joining game") > 0) {
            str := SubStr(A_LoopReadLine,InStr(A_LoopReadLine,"'")+1)
            str := SubStr(str,1,InStr(str,"'")-1)
            jobID := str
            str := SubStr(A_LoopReadLine,InStr(A_LoopReadLine," place ")+7)
            str := SubStr(str,1,InStr(str," at ")-1)
            placeID := str
            update := true
            joined := false
        } else if(InStr(A_LoopReadLine,"[FLog::Network] Join snapshot timer:") && !joined) {
            joined := true
            update := true
        } else if(InStr(A_LoopReadLine,"[DFLog::NetworkClient] Client:Disconnect") && joined) {
            joined := false
            update := true
        } else if(InStr(A_LoopReadLine,"[FLog::Output] NoReload Detector: Deeplinking NoReload!")) {
            ignoreLog.Set(path,true)
        } 
        while(current>=size) {
            Sleep delay
            if(path!=getLogFilePath()) {
                break reader
            }
            current := size
            size := FileGetSize(path)
            if(update) {
                try {
                    FileDelete("info\game")
                }
                FileAppend(placeID "`n" jobID "`n" joined,"info\game")
                update := false
            }
        }
    }
}
