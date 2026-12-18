# Молоток от первого лица

Исходник — [Wooden Hammer 01](https://polyhaven.com/a/wooden_hammer_01) от James Ray Cock, Poly Haven, CC0. Для игры достаточно готовых файлов в `gamemodes/smashtube/content`.

## Пересборка в Windows

1. Распакуй glTF 1K в отдельную папку. Помести в неё `wooden_hammer_01_1k.gltf`, `wooden_hammer_01.bin` и `wooden_hammer_01_diff_1k.jpg`. Последний файл может лежать в подпапке `textures` архива.
2. Открой PowerShell в корне репозитория. Подставь свои пути к исходникам и отдельной рабочей папке. Для второго шага нужны StudioMDL и VTEX из GMod.

```powershell
python tools/hammer/build.py C:\hammer\source C:\hammer\work
./tools/hammer/build.ps1 -Source C:\hammer\source -Stage C:\hammer\work
```

Для нестандартной библиотеки Steam передай скрипту параметр `-GamePath` с путём к папке GarrysMod. Компиляторы работают в отдельной папке. Скрипт копирует MDL, VVD, VTX и VTF в репозиторий. Материал VMT хранится рядом с VTF.

## Проверка

Корень модели расположен на ударной поверхности бойка. В [SWEP](../../gamemodes/smashtube/entities/weapons/weapon_st_hammer.lua) функция `CalcViewModelView` ведёт модель к точке попадания. Сервер определяет эту точку при отпускании ЛКМ.

На gm_construct положи телефон на H. Проверь замах и попадание на обычном приближении и с зажатой ПКМ. В обоих случаях должен быть виден только молоток. Проверь, что E и R возвращают телефон в руку и убирают модель оружия.
