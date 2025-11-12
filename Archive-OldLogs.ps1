# Путь к папке с логами
$LogPath = "C:\Logs"
# Путь для сохранения архивов
$ArchivePath = "C:\Logs\Archive"
# Количество дней для архивации
$DaysOld = 30
# Путь для лог-файла скрипта
$ScriptLogPath = "C:\Logs\ArchiveScript.log"

function Write-ScriptLog {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    "$timestamp - $Message" | Out-File $ScriptLogPath -Append
}

try {
    # Проверка существования папки с логами
    if (-not (Test-Path $LogPath)) {
        throw "Источник логов $LogPath не существует"
    }

    # Создание папки для архивов при необходимости
    if (-not (Test-Path $ArchivePath)) {
        New-Item -ItemType Directory -Path $ArchivePath -Force | Out-Null
        Write-ScriptLog "Создана папка для архивов: $ArchivePath"
    }

    # Расчет даты для фильтрации
    $CutoffDate = (Get-Date).AddDays(-$DaysOld).Date

    # Получение файлов для архивации
    $FilesToArchive = Get-ChildItem -Path $LogPath -File | 
                      Where-Object { $_.LastWriteTime -lt $CutoffDate }

    if (-not $FilesToArchive) {
        Write-ScriptLog "Файлы для архивации не найдены"
        exit 0
    }

    # Группировка по месяцу/году для создания архивов
    $FileGroups = $FilesToArchive | Group-Object -Property {
        $_.LastWriteTime.ToString("yyyy-MM")
    }

    foreach ($Group in $FileGroups) {
        # Формирование имени архива
        $ZipFileName = "Logs_$($Group.Name).zip"
        $ZipFilePath = Join-Path $ArchivePath $ZipFileName

        # Создание временной папки
        $TempFolder = Join-Path $env:TEMP "LogArchive_$([Guid]::NewGuid().ToString())"
        New-Item -ItemType Directory -Path $TempFolder -Force | Out-Null

        try {
            # Копирование файлов во временную папку
            foreach ($File in $Group.Group) {
                $TempFile = Join-Path $TempFolder $File.Name
                Copy-Item $File.FullName -Destination $TempFile -ErrorAction Stop
            }

            # Создание ZIP-архива (PowerShell 5.0+)
            Compress-Archive -Path "$TempFolder\*" -DestinationPath $ZipFilePath -Update -CompressionLevel Optimal

            Write-ScriptLog "Создан архив: $ZipFileName (файлов: $($Group.Group.Count))"
        }
        finally {
            # Очистка временной папки
            if (Test-Path $TempFolder) {
                Remove-Item $TempFolder -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
    }

    # Удаление заархивированных файлов
    $FilesToArchive | Remove-Item -Force -ErrorAction SilentlyContinue
    Write-ScriptLog "Архивация завершена. Удалено исходных файлов: $($FilesToArchive.Count)"
}
catch {
    $errorMessage = "Ошибка: $($_.Exception.Message)"
    Write-ScriptLog $errorMessage
    Write-Error $errorMessage
    exit 1
}