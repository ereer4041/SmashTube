# SmashTube

**Мультиплеерный режим для Garry’s Mod про жизнь техтокера.** Рабочее название · Игровой прототип 0.0.3-dev.8

[Установка и управление](docs/PROTOTYPE.md) · [Дизайн-документ](docs/GDD.md) · [План разработки](docs/ROADMAP.md) · [English](#english)

Покупаешь на барахолке коробку старых телефонов. Из двух убитых Redmi собираешь один рабочий. Продать его и купить штатив или проверить, переживёт ли он полёт по лестнице?

Включаешь на экране мем, второй рукой начинаешь снимать. Телефон исчезает за перилами. Снизу всё ещё слышна музыка. Теперь надо найти его и показать зрителям, что уцелело.

## Что задумано

- **Ремонт и разрушение связаны.** Стекло может треснуть, а сенсор остаться рабочим. Состояние каждой детали влияет на ремонт и цену.
- **Снимают сами игроки.** Можно держать камеру, поставить её на штатив или позвать друга. У каждого игрока свой канал.
- **Место выбираешь ты.** Подъезд на карте из Workshop, крыша в gm_bigcity или собственная студия на gm_flatgrass.
- **У заработка есть цель.** Покупай лоты, запчасти, камеры и материалы для строительства.

## Состояние проекта

В **0.0.3-dev.8** можно испытать iPhone 6s в цвете «Серый космос». В новом хвате мизинец поддерживает нижнюю грань. Зажми ПКМ, чтобы поднести экран ближе, или B, чтобы осмотреть крышку. [Исходник модели для Blender](tools/iphone6s/build.py) входит в репозиторий.

**Молоток.** Зажми H и наведи зелёный контур на пол, стол или другую ровную поверхность. Отпусти H, чтобы положить телефон экраном вверх и взять молоток. Камера сама приблизит аппарат. Удерживай ПКМ для крупного плана. Наведи точку на стекло, зажми ЛКМ для замаха и отпусти. Нажми E для подбора.

Стекло и матрица повреждаются отдельно. Подними телефон после падения и наклони его на свету. От бокового удара по стеклу расходятся длинные тонкие трещины. Их хорошо видно на светлом фоне. Попробуй `st_wallpaper 1` в консоли и верни исходные обои командой `st_wallpaper 0`. При повороте кисти свет ловят отдельные грани. Повторные удары дробят участки между старыми трещинами даже после того, как экран погас. При повторных сильных ударах на краю выкрашиваются кусочки стекла. Под ними остаётся виден нижний слой. Форма вылетевшего осколка совпадает с выемкой. Если матрица пострадала, под стеклом могут появиться пятна и полосы. Состояние обеих деталей видно внизу слева.

Зажми ЛКМ и веди руку мышью. Подними телефон, взмахни вниз и отпусти ЛКМ, чтобы бросить вперёд. Для подброса взмахни вверх. Сила зависит от движения мыши. Пунктир показывает траекторию до первого касания, кольцо — примерное место удара. Чтобы сохранить хват, нажми ПКМ или дождись исчезновения пунктира.

ПКМ поворачивает кисть, колесо меняет вылет, нажатие колеса подбрасывает аппарат. X позволяет ударить телефоном о поверхность или пнуть его на земле. Публикации в Steam Workshop ещё нет.

Для молотка использованы геометрия и текстура [Wooden Hammer 01](https://polyhaven.com/a/wooden_hammer_01) от James Ray Cock, Poly Haven (CC0). После укладки GMod показывает молоток от первого лица через SWEP с моделью `v_hammer.mdl`. В этом режиме руки отключены. Готовая модель и текстура входят в сборку. [Как пересобрать модель](tools/hammer/README.md).

Проект планируется с открытым исходным кодом. Лицензия пока не выбрана. Для сторонних материалов перед включением в проект проверяем условия использования.

## English

SmashTube is a planned Garry’s Mod multiplayer gamemode about repairing second-hand phones and filming crash tests. Players can trade parts, build studios and run their own short-video channels on community maps.

Prototype 0.0.3-dev.8 includes an original Space Gray iPhone 6s model. Hold B to inspect the back. Copy the gamemodes folder into GarrysMod/garrysmod, select SmashTube and start gm_construct. Hold left click to move the hand. Raise it and swing down to pitch forward, or flick upward to toss. Release while the dotted arc is visible. Throw power comes from mouse motion. Right click cancels a throw. Hold right click alone for a closer look and move the mouse to tilt the screen. Glass fractures and LCD faults accumulate independently and persist through pickup. Try `st_wallpaper 1` for the bright lake background and `st_wallpaper 0` to restore the original. Cracks stop at older fractures. Repeated impacts split the remaining pieces even after the LCD goes dark. Small facets catch the light as you tilt the glass. Repeated hard strikes can dislodge pieces of the cover. Each flying fragment matches the shape of the missing glass. Scroll to adjust reach, middle click to toss, E to catch, G to drop, X to strike or kick and R for a fresh phone. Hold H to preview placement on a flat surface. Release H to lay down the phone and equip the hammer. It uses a native Source viewmodel without arms. The camera zooms in as you look at the phone. Hold right click for a closer view and release left click after a windup to hit the spot under the reticle. Press E to retrieve the phone. No Workshop dependencies.
