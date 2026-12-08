# Box Sim (Godot 4.3)

Фан-симулятор боксов с 3D-персонажами. Все модели собираются кодом из примитивов (своих ассетов нет, ничего чужого).

## Файлы
- main.gd — вся игра (данные бойцов, шансы, боксы, UI, сохранения)
- main.tscn — одна пустая сцена со скриптом
- project.godot, export_presets.cfg, icon.svg — настройки проекта
- .github/workflows/build.yml — сборка APK (единственная папка, её GitHub требует)

## Сборка
Залей всё в репозиторий -> вкладка Actions -> Build APK -> Artifacts -> box-sim-apk.

## Что менять
В начале main.gd: RARITIES (шансы), BOXES (цены и множители), CHARACTERS (имена и редкость).
