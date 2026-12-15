# SmashTube

**Мультиплеерный режим для Garry’s Mod про жизнь техтокера.** Рабочее название · Игровой прототип 0.0.2-dev.7

[Установка и управление](docs/PROTOTYPE.md) · [Дизайн-документ](docs/GDD.md) · [План разработки](docs/ROADMAP.md) · [English](#english)

Покупаешь на барахолке коробку старых телефонов. Из двух убитых Redmi собираешь один рабочий. Продать его и купить штатив или проверить, переживёт ли он полёт по лестнице?

Включаешь на экране мем, второй рукой начинаешь снимать. Телефон исчезает за перилами. Снизу всё ещё слышна музыка. Теперь надо найти его и показать зрителям, что уцелело.

## Что задумано

- **Ремонт и разрушение связаны.** Стекло может треснуть, а сенсор остаться рабочим. Состояние каждой детали влияет на ремонт и цену.
- **Снимают сами игроки.** Можно держать камеру, поставить её на штатив или позвать друга. У каждого игрока свой канал.
- **Место выбираешь ты.** Подъезд на карте из Workshop, крыша в gm_bigcity или собственная студия на gm_flatgrass.
- **У заработка есть цель.** Покупай лоты, запчасти, камеры и материалы для строительства.

## Состояние проекта

В прототипе **0.0.2-dev.7** зажми ЛКМ и целься мышью. Пунктир показывает траекторию до первого касания, кольцо — примерное место удара. Отпусти ЛКМ для броска или нажми ПКМ для отмены. Сила зависит от времени удержания. При броске рука движется вперёд и разжимает пальцы.

Чтобы двигать рукой отдельно, зажми ПКМ. Левый Alt + ПКМ поворачивает кисть, колесо меняет вылет, нажатие колеса подбрасывает аппарат. X позволяет ударить телефоном о поверхность или пнуть его на земле. Для бросков взмахом включи `st_swipe 1`. Публикации в Steam Workshop ещё нет.

Проект планируется с открытым исходным кодом. Лицензия пока не выбрана. Для сторонних материалов перед включением в проект проверяем условия использования.

## English

SmashTube is a planned Garry’s Mod multiplayer gamemode about repairing second-hand phones and filming crash tests. Players can trade parts, build studios and run their own short-video channels on community maps.

Prototype 0.0.2-dev.7 tests right-hand control with a visual phone dummy. Copy the gamemodes folder into GarrysMod/garrysmod, select SmashTube and start gm_construct. Hold left click to charge, aim with the mouse and release to throw. The dotted path ends at the estimated first impact. Right click cancels the throw. Right drag moves the hand, Alt + right drag rotates the wrist. Scroll to adjust reach, middle click to toss, E to catch, G to drop, X to strike or kick and R for a fresh phone. Use `st_swipe 1` for gesture throws. No Workshop dependencies.
