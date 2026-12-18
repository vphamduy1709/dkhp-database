@echo off
rem Compile and run the app. Code page 65001 = UTF-8, needed to display Vietnamese.
cd /d "%~dp0"
chcp 65001 >nul <nul
if not exist "lib\postgresql-*.jar" (
    echo Missing JDBC driver in lib\ - see README.md
    exit /b 1
)
javac -encoding UTF-8 -cp "lib/*" -d bin src/*.java || exit /b 1
java -cp "bin;lib/*" App
