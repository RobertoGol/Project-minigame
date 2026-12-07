const CONFIG = {
	camAngle: Math.PI / 4,
	camPitch: Math.PI / 5.2,
	camZoom: 18,
	crouchSpeed: 2.8,
	walkSpeed: 5.5,
	runSpeed: 10.5,
	jumpForce: 8.5,
	gravity: 22.0,
	combatMoveRadius: 6.0,
	carSpeed: 15.0
};

const CLASSES = {
	guardian: { name: 'Страж', hp: 150, mp: 50, aggroMult: 2.5, stealthMult: 0.5, baseDamage: 15 },
	assassin: { name: 'Разбойник', hp: 100, mp: 70, aggroMult: 0.5, stealthMult: 2.0, baseDamage: 10 },
	sorcerer: { name: 'Чародей', hp: 80, mp: 150, aggroMult: 1.0, stealthMult: 1.0, baseDamage: 5 }
};

const SUBCLASSES = {
	mechanic: { name: 'Механик', desc: 'Крафт деталей для машины дешевле на 50%' },
	cook: { name: 'Повар', desc: 'Еда восстанавливает HP и MP' },
	alchemist: { name: 'Алхимик', desc: 'Зелья дают временный бафф к Агро' }
};

const VEHICLES = {
    car:   { name: 'Ретро-Авто', speed: 15, turnSpeed: 3, color: 0x8c3b3b, canFly: false },
    bike:  { name: 'Мотоцикл', speed: 22, turnSpeed: 5, color: 0x222222, canFly: false },
    tank:  { name: 'Танк (ИИ)', speed: 8, turnSpeed: 2, color: 0x4a5d23, canFly: false },
    heli:  { name: 'Вертолет', speed: 18, turnSpeed: 2.5, color: 0x1a5b8c, canFly: true },
    plane: { name: 'Самолет', speed: 30, turnSpeed: 1.5, color: 0xd1d1d1, canFly: true }
};

const GAME_STATE = {
	isCombatMode: false,
	timeState: 0,
	baseMaxHp: 150, // Базовое здоровье (до вычета радиации)
	hp: 100,
	maxHp: 100,
	mp: 80,
	maxMp: 80,
	ap: 100,
	aggro: 0,
	scrap: 0, 
	isDriving: false,
	playerClass: null,
	playerSubclass: null,
    carParts: 0, 
    carLevel: 0,  
    trunkScrap: 0, 
    currentVehicle: null, 
    vehicleType: null,    
    equippedWeapon: null, // Добавлено для оружия
	
    // --- НОВАЯ СИСТЕМА ВЫЖИВАНИЯ ---
    rads: 0,          // Радиация (уменьшает макс. HP)
    maxRads: 100,     // Максимальная радиация
    hunger: 100,      // Сытость (100 - сыт, 0 - голоден)
    thirst: 100,      // Жажда (100 - не хочет пить, 0 - обезвожен)
    diseases: [],     // Болезни

	// --- S.P.E.C.I.A.L. (Статы Fallout) ---
    special: {
        strength: 1,     // Сила (влияет на урон в ближнем бою и переносимый вес)
        perception: 1,   // Восприятие (влияет на V.A.T.S.)
        endurance: 1,    // Выносливость (влияет на HP)
        charisma: 1,     // Харизма (влияет на цены у торговцев)
        intelligence: 1, // Интеллект (влияет на крафт)
        agility: 1,      // Ловкость (влияет на AP)
        luck: 1          // Удача (влияет на криты и лут)
    }
};

function loadThreeAndStart(onReady) {
	const primaryUrl = 'https://unpkg.com/three@0.128.0/build/three.min.js';
	const backupUrl = 'https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js';
	const s1 = document.createElement('script');
	s1.src = primaryUrl;
	s1.onload = onReady;
	s1.onerror = function() {
		const s2 = document.createElement('script');
		s2.src = backupUrl;
		s2.onload = onReady;
		document.body.appendChild(s2);
	};
	document.body.appendChild(s1);
}