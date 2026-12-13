# PROTOTYPE - NOT FOR PRODUCTION
# Question: Can a mobile BR loop feel complete with a sword starter that never damages builds?
# Date: 2026-12-13
extends Node

const MODE_NONE := 0
const MODE_SERVER := 1
const MODE_CLIENT := 2
const MODE_LOCAL := 3

const MAX_PLAYERS := 32
const TICK_RATE := 20.0
const MAP_RADIUS := 220.0
const CHEST_COUNT := 26
const WALL_HP := 150.0
const WALL_GRID := 2.0
const PLAYER_SPEED := 7.0
const SPRINT_SPEED := 11.5
const JUMP_VELOCITY := 8.5
const GRAVITY := 22.0

enum DropState { PLANE, FREEFALL, PARACHUTE, LANDED }

const WEAPONS := {
	"sword": {"label": "Меч", "kind": "melee", "damage": 34.0, "rate": 0.45, "range": 2.8, "mag": 0},
	"pistol": {"label": "Пистолет", "kind": "gun", "damage": 18.0, "rate": 0.28, "range": 70.0, "mag": 12, "pellets": 1, "spread": 0.02},
	"smg": {"label": "Пистолет-пулемёт", "kind": "gun", "damage": 12.0, "rate": 0.085, "range": 50.0, "mag": 30, "pellets": 1, "spread": 0.055},
	"rifle": {"label": "Автомат", "kind": "gun", "damage": 24.0, "rate": 0.11, "range": 100.0, "mag": 30, "pellets": 1, "spread": 0.022},
	"lmg": {"label": "Пулемёт", "kind": "gun", "damage": 20.0, "rate": 0.075, "range": 110.0, "mag": 75, "pellets": 1, "spread": 0.06},
	"shotgun": {"label": "Дробовик", "kind": "gun", "damage": 11.0, "rate": 0.85, "range": 30.0, "mag": 6, "pellets": 8, "spread": 0.13},
	"sniper": {"label": "Снайперская винтовка", "kind": "gun", "damage": 95.0, "rate": 1.4, "range": 200.0, "mag": 5, "pellets": 1, "spread": 0.003},
}

const WEAPON_ORDER := ["sword", "pistol", "smg", "rifle", "lmg", "shotgun", "sniper"]

const BUFFS := {
	"edge": {"label": "Остриё", "desc": "+40% урона мечом"},
	"swift": {"label": "Быстрая рука", "desc": "+40% скорости замаха"},
	"vamp": {"label": "Кровопийца", "desc": "+18 HP за убийство мечом"},
	"frost": {"label": "Мороз", "desc": "замедляет цель на 2 сек"},
	"shock": {"label": "Разряд", "desc": "урон разлетается по целям рядом"},
	"titan": {"label": "Титан", "desc": "+30 HP и +30 брони"},
}

const CHEST_CONTENTS := ["pistol", "smg", "rifle", "lmg", "shotgun", "sniper"]
