# SmashTube

**Мультиплеерный режим для Garry’s Mod про жизнь техтокера.** Рабочее название · Игровой прототип 0.0.2-dev.6

[Установка и управление](docs/PROTOTYPE.md) · [Дизайн-документ](docs/GDD.md) · [План разработки](docs/ROADMAP.md) · [English](#english)

Покупаешь на барахолке коробку старых телефонов. Из двух убитых Redmi собираешь один рабочий. Продать его и купить штатив или проверить, переживёт ли он полёт по лестнице?

Включаешь на экране мем, второй рукой начинаешь снимать. Телефон исчезает за перилами. Снизу всё ещё слышна музыка. Теперь надо найти его и показать зрителям, что уцелело.

## Что задумано

- **Ремонт и разрушение связаны.** Стекло может треснуть, а сенсор остаться рабочим. Состояние каждой детали влияет на ремонт и цену.
- **Снимают сами игроки.** Можно держать камеру, поставить её на штатив или позвать друга. У каждого игрока свой канал.
- **Место выбираешь ты.** Подъезд на карте из Workshop, крыша в gm_bigcity или собственная студия на gm_flatgrass.
- **У заработка есть цель.** Покупай лоты, запчасти, камеры и материалы для строительства.

## Состояние проекта

В прототипе **0.0.2-dev.6** зажми ЛКМ и веди телефон мышью. Быстро взмахни и отпусти для броска или останови руку, чтобы сохранить хват. Взмах вверх подбрасывает аппарат над головой. Для броска вперёд уведи руку вправо-вверх до надписи «ЗАМАХ», резко проведи вниз и отпусти ЛКМ. ПКМ поворачивает кисть, колесо меняет расстояние до экрана, нажатие колеса подбрасывает аппарат. Ударить о поверхность можно взмахом или через X. На земле X позволяет пнуть телефон. Классическая схема доступна через `st_classic 1`. Публикации в Steam Workshop ещё нет.

Проект планируется с открытым исходным кодом. Лицензия пока не выбрана. Для сторонних материалов перед включением в проект проверяем условия использования.

## English

SmashTube is a planned Garry’s Mod multiplayer gamemode about repairing second-hand phones and filming crash tests. Players can trade parts, build studios and run their own short-video channels on community maps.

Prototype 0.0.2-dev.6 tests right-hand control with a visual phone dummy. Copy the gamemodes folder into GarrysMod/garrysmod, select SmashTube and start gm_construct. Hold left click to move the hand. Release during a quick swipe to throw, or pause before releasing to keep the phone. Right drag rotates the wrist. Scroll to adjust reach, middle click to toss, E to catch, G to drop, X to strike or kick and R for a fresh phone. Use `st_classic 1` for the previous controls. No Workshop dependencies.
