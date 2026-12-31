@echo off
rem Coloque este arquivo DENTRO da pasta its-a-long-way e de dois cliques.
if not exist project.godot (echo Pasta errada: coloque dentro de its-a-long-way & pause & exit /b)
rmdir /s /q scripts\cenas
rmdir /s /q scripts\animacoes
rmdir /s /q scripts\carros
del animacoes\UAL1_Standard_RM.glb animacoes\UAL1_Standard_RM.glb.import
del scripts\leve.gd scripts\leve.gd.uid
echo Pronto. Abra a Godot.
pause
