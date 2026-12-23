# Секретные этажи — сцены, арт и тексты

## Редактируемые комнаты

| Комната | Сцена | Что менять |
|---|---|---|
| Старт Кереса | `keres_start.tscn` | Пол, фон, проходы и позиции `UpperAlcove` / `LowerAlcove` |
| Босс Кереса | `keres_boss.tscn` | Арена и инстанс `MiniBoss` |
| Магазин Кереса | `keres_shop.tscn` | `Merchant Frames`, `Buff Icons`, маркеры `Tables/Table1`–`Table4`, `SecretExit` |
| Старт Марии | `maria_start.tscn` | Пол и фон |
| Босс Марии | `maria_boss.tscn` | Арена и инстанс `MiniBoss` |
| Магазин Марии | `maria_shop.tscn` | `Merchant Frames`, маркеры `Tables/Table1`–`Table5`, `SecretExit` |
| Вход к машине фон Кемпелена | `kempelen_start.tscn` | Верхняя дверь `Door_Up` и сразу доступный люк `SecretExit` |
| Мастерская | `kempelen_machine_room.tscn` | Нижняя дверь `Door_Down`, `Machine`, маркер сундука для Treasure Map |

`room_shell.tscn` задаёт общий размер, стены, двери и границы камеры. `shop_shell.tscn` задаёт общий шаблон магазина. `keres_alcove.tscn` — шаблон обеих разрушаемых стен; `WallArt` — видимая часть стены, `Darkness` — маска, `RewardLeft` / `RewardRight` — места двух statup. Обе стены используют `Wall Hp` стартовой комнаты Кереса (250). Для изменения арт-узла только в одной комнате переопредели его в её сцене.

**Promotion (III тир)** — `game/objects/items/scenes/tier 3/Promotion.tscn`. Имя и обе подсказки находятся на корне. Для `Item Icon` и `Sprite2D.texture` используется `image/items/3 tier/Promotion.png` (24×24).

## Von Kempelen's Machine

Обе комнаты наследуют `kempelen_room.tscn`. В ней находятся стены, границы камеры, `BG_bounds` и `TileMapLayer`. При загрузке `kempelen_room.gd` берёт фон, набор тайлов и разметку пола из сцены магазина исходной локации. Для Египта действует обычная новогодняя замена тайлов.

В `kempelen_machine.tscn` узел `Body` содержит четыре кадра 240×96 из `image/rooms/kempelen/`: от `KempelenMachine1.png` до `KempelenMachine4.png` в порядке увеличения повреждений. Масштаб по обеим осям — 4. `Housing` задаёт коллизию корпуса, `ItemIcon` показывает загруженный предмет. Зоны взаимодействия слева направо — `Reset`, `Slot`, `Lever`. Маркеры `Outlet` и `Landing` задают начало и конец полёта предметов.

Цены и текст оплаты находятся в `kempelen_machine.gd`. Достижение `von_kempelens_machine` зарегистрировано в `z_global_scripts/AchivementAndStatsRegistry.gd`.

## Секретные люки

Подписи люков задаются в `game/presets/doors/hatch.gd`. В сценах `keres_hatch.tscn`, `maria_hatch.tscn` и `kempelen_hatch.tscn` кадры меняются в `AnimatedSprite2D` → `Sprite Frames`. В соответствующих папках `image/rooms/keres/`, `image/rooms/maria/` и `image/rooms/kempelen/` лежат `hatch_closed.png` и `hatch_open.png` (56×54).

## Какого арта не хватает

| Что нарисовать | Куда поставить | Что сейчас |
|---|---|---|
| Пол, внешние стены, фон и декор Кереса | `TileMapLayer` или отдельные спрайты в комнатах Кереса | Цветные полигоны `Background` / `Floor` |
| Пол, внешние стены, фон и декор Марии | Аналогично в комнатах Марии | Цветные полигоны |
| Разрушаемая верхняя/нижняя стена Кереса | `keres_alcove.tscn`, `WallArt`. Верхняя стена зеркалит нижнюю | Полоса; при разрушении исчезает |
| Керес и Мария: спрайты будущих боссов | Новые сцены боссов вместо `MiniBoss` в соответствующих комнатах | Обычные маленькие пауки; анимации стоит рисовать после выбора атак |
| Торговец-мимик: кадры `idle` и `buy` | `keres_shop.tscn` → `Merchant Frames` | Перекрашенный люк |
| Ангел-торговец: кадры `idle` и `buy` | `maria_shop.tscn` → `Merchant Frames` | Перекрашенный люк |
| Девять иконок баффов Кереса | `keres_shop.tscn` → `Buff Icons`; ключи в таблице ниже | Золотой `+`. Тиры могут использовать одну и ту же иконку |
| Две HUD-иконки: положительные и отрицательные эффекты | `game/HUD/SecretStatus.tscn` → `Buff Icon` / `Debuff Icon` | Зелёная плашка `+` и красная `−` |
