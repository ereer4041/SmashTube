# SmashTube

**Мультиплеерный режим для Garry’s Mod про жизнь техтокера.** Рабочее название · Игровой прототип 0.0.2-dev.10

[Установка и управление](docs/PROTOTYPE.md) · [Дизайн-документ](docs/GDD.md) · [План разработки](docs/ROADMAP.md) · [English](#english)

Покупаешь на барахолке коробку старых телефонов. Из двух убитых Redmi собираешь один рабочий. Продать его и купить штатив или проверить, переживёт ли он полёт по лестнице?

Включаешь на экране мем, второй рукой начинаешь снимать. Телефон исчезает за перилами. Снизу всё ещё слышна музыка. Теперь надо найти его и показать зрителям, что уцелело.

## Что задумано

- **Ремонт и разрушение связаны.** Стекло может треснуть, а сенсор остаться рабочим. Состояние каждой детали влияет на ремонт и цену.
- **Снимают сами игроки.** Можно держать камеру, поставить её на штатив или позвать друга. У каждого игрока свой канал.
- **Место выбираешь ты.** Подъезд на карте из Workshop, крыша в gm_bigcity или собственная студия на gm_flatgrass.
- **У заработка есть цель.** Покупай лоты, запчасти, камеры и материалы для строительства.

## Состояние проекта

Первый телефон в **0.0.2-dev.10** — iPhone 6s в цвете «Серый космос». Удерживай B, чтобы осмотреть крышку. [Исходник модели для Blender](tools/iphone6s/build.py) входит в репозиторий.

Зажми ЛКМ и веди руку мышью. Подними телефон, взмахни вниз и отпусти ЛКМ, чтобы бросить вперёд. Для подброса взмахни вверх. Сила зависит от движения мыши. Пунктир показывает траекторию до первого касания, кольцо — примерное место удара. Чтобы сохранить хват, нажми ПКМ или дождись исчезновения пунктира.

ПКМ поворачивает кисть, колесо меняет вылет, нажатие колеса подбрасывает аппарат. X позволяет ударить телефоном о поверхность или пнуть его на земле. Публикации в Steam Workshop ещё нет.

Проект планируется с открытым исходным кодом. Лицензия пока не выбрана. Для сторонних материалов перед включением в проект проверяем условия использования.

## English

SmashTube is a planned Garry’s Mod multiplayer gamemode about repairing second-hand phones and filming crash tests. Players can trade parts, build studios and run their own short-video channels on community maps.

Prototype 0.0.2-dev.10 includes an original Space Gray iPhone 6s model. Hold B to inspect the back. Copy the gamemodes folder into GarrysMod/garrysmod, select SmashTube and start gm_construct. Hold left click to move the hand. Raise it and swing down to pitch forward, or flick upward to toss. Release while the dotted arc is visible. Throw power comes from mouse motion. Right click cancels the throw and rotates the wrist. Scroll to adjust reach, middle click to toss, E to catch, G to drop, X to strike or kick and R for a fresh phone. No Workshop dependencies.
