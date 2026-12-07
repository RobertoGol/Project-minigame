// actions.js - Игровая логика и действия
const GameActions = {
    player: null,
    world: null,

    init: function(player, world) {
        this.player = player;
        this.world = world;
    },

    selectClass: function(className) {
        GAME_STATE.playerClass = className;
        const stats = CLASSES[className];
        
        GAME_STATE.maxHp = stats.hp; GAME_STATE.hp = stats.hp;
        GAME_STATE.maxMp = stats.mp; GAME_STATE.mp = stats.mp;
        GAME_STATE.baseMaxHp = stats.hp; // Запоминаем базовое HP
        GAME_STATE.rads = 0; // Сбрасываем радиацию при старте
        
        document.getElementById('max-hp').innerText = GAME_STATE.maxHp;
        document.getElementById('max-mp').innerText = GAME_STATE.maxMp;
        UI.updateStats();
        
        const subKeys = Object.keys(SUBCLASSES);
        GAME_STATE.playerSubclass = subKeys[Math.floor(Math.random() * subKeys.length)];
        
        document.getElementById('class-selection').style.display = 'none';
        document.getElementById('ui').style.display = 'block';
        document.getElementById('bottom-bar').style.display = 'flex';
        document.getElementById('wb-subclass').innerText = SUBCLASSES[GAME_STATE.playerSubclass].name;

        if (this.player) {
            this.player.classData = stats;
        }

        if (className === 'sorcerer') {
            WeaponManager.equip('magic_staff');
        } else if (className === 'assassin') {
            WeaponManager.equip('scrap_sword');
        } else {
            WeaponManager.equip('pipe_pistol');
        }
    },

    interact: function() {
        const player = this.player;
        const world = this.world;

        if (GAME_STATE.isDriving) {
            GAME_STATE.isDriving = false;
            GAME_STATE.currentVehicle = null;
            GAME_STATE.vehicleType = null;
            player.group.position.x -= 3; 
            return;
        }

        const nearestLoot = LootManager.getNearestLoot(player.group.position);
        if (nearestLoot) {
            LootManager.pickup(nearestLoot);
            return;
        }

        if (world.workbench && world.workbench.parent) {
            const currentLoc = world.workbench.parent;
            const terminal = currentLoc.children.find(c => c.userData.isTerminal);
            
            if (terminal && player.group.position.distanceTo(terminal.position) < 3.5) {
                const nextLoc = currentLoc.name === 'Location_camp' ? 'ruins' : 'camp';
                window.changeLocation(nextLoc);
                alert(`Быстрое перемещение в: ${nextLoc === 'camp' ? 'Лагерь' : 'Руины'}`);
                return;
            }
        }

        if (world.workbench && player.group.position.distanceTo(world.workbench.position) < 3.5) {
            document.getElementById('workbench-menu').style.display = 'block';
            return;
        }

        if (world.scrapNode && player.group.position.distanceTo(world.scrapNode.position) < 3.5) {
            ItemManager.add('scrap', 3);
            UI.updateStats();
            world.scrapNode.visible = false;
            setTimeout(() => world.scrapNode.visible = true, 10000);
            return;
        }

        if (VehicleManager.vehicles) {
            let nearestVehicle = null;
            let minDist = 3.0;

            VehicleManager.vehicles.forEach(v => {
                const doorPos = v.userData.door.getWorldPosition(new THREE.Vector3());
                const dist = player.group.position.distanceTo(doorPos);
                if (dist < minDist) {
                    minDist = dist;
                    nearestVehicle = v;
                }
            });

            if (nearestVehicle) {
                GAME_STATE.isDriving = true;
                GAME_STATE.currentVehicle = nearestVehicle;
                GAME_STATE.vehicleType = nearestVehicle.userData.type;
                return;
            }
        }
    },

    craftItem: function(type) {
        let cost = 1;
        if (GAME_STATE.playerSubclass === 'mechanic' && type === 'car_part') cost = 1; 
        else if (type === 'car_part') cost = 3;

        if (ItemManager.get('scrap') >= cost) {
            ItemManager.remove('scrap', cost);
            
            if (type === 'stimpak') {
                ItemManager.add('stimpak', 1);
                alert('Стимпак создан!');
            } else if (type === 'food' && GAME_STATE.playerSubclass === 'cook') {
                GAME_STATE.hp = Math.min(GAME_STATE.maxHp, GAME_STATE.hp + 20);
                GAME_STATE.mp = Math.min(GAME_STATE.maxMp, GAME_STATE.mp + 20);
                alert('Еда Повара восстановила HP и MP!');
            } else if (type === 'car_part') {
                GAME_STATE.carParts += 1;
                alert(`Деталь для машины создана! В инвентаре: ${GAME_STATE.carParts} шт.`);
            }
            UI.updateStats();
        } else {
            alert('Недостаточно хлама!');
        }
    },

    useSkill: function(num) {
        const enemy = this.world.enemy;
        if (!enemy) return;
        
        const distToEnemy = this.player.group.position.distanceTo(enemy.position);
        const weaponId = GAME_STATE.equippedWeapon;
        const classStats = CLASSES[GAME_STATE.playerClass] || { baseDamage: 10 };
        const weapon = WeaponManager.registry[weaponId] || { name: 'Кулак', damage: classStats.baseDamage };

        if (num === 1) {
            if (GAME_STATE.mp >= 10 && distToEnemy < 5) {
                GAME_STATE.mp -= 10;
                let dmg = weapon.damage + 10;
                if (GAME_STATE.playerClass === 'assassin') {
                    CombatSystem.damageEnemy(enemy, dmg, true); 
                    GAME_STATE.aggro += 10;
                } else {
                    CombatSystem.damageEnemy(enemy, dmg);
                    GAME_STATE.aggro += 50; 
                }
                document.getElementById('aggro-val').innerText = GAME_STATE.aggro;
            } else {
                alert('Слишком далеко или мало MP!');
            }
        } else if (num === 2) {
            if (GAME_STATE.mp >= 15) {
                GAME_STATE.mp -= 15;
                if (GAME_STATE.playerClass === 'guardian') {
                    GAME_STATE.aggro += 100;
                    alert('[Страж] Якорный Клич!');
                } else {
                    GAME_STATE.aggro -= 20;
                    alert('[Разбойник] Уклонение!');
                }
                document.getElementById('aggro-val').innerText = GAME_STATE.aggro;
            }
        } else if (num === 3) {
            VatsManager.toggle();
        } else if (num === 4) {
            if (GAME_STATE.playerSubclass === 'mechanic') {
                alert('[Механик] Вы чините броню (Восстановлено 20 AP)');
                GAME_STATE.ap = Math.min(100, GAME_STATE.ap + 20);
            } else {
                alert('[Устное Искусство] Вы анализируете врага...');
            }
        }
        UI.updateStats();
    },

    getInteractionState: function(player, world) {
        const state = {
            nearWorkbench: world.workbench ? player.group.position.distanceTo(world.workbench.position) < 3.5 : false,
            nearScrap: world.scrapNode ? player.group.position.distanceTo(world.scrapNode.position) < 3.5 : false,
            nearLoot: LootManager.getNearestLoot(player.group.position) !== null,
            nearHood: false, 
            nearTrunk: false, 
            nearDoor: false
        };

        if (VehicleManager.vehicles) {
            VehicleManager.vehicles.forEach(v => {
                const doorPos = v.userData.door.getWorldPosition(new THREE.Vector3());
                if (player.group.position.distanceTo(doorPos) < 3.0) {
                    state.nearDoor = true;
                }
                
                // На будущее, если добавим капот и багажник
                if (v.userData.hood) {
                     const hoodPos = v.userData.hood.getWorldPosition(new THREE.Vector3());
                     if (player.group.position.distanceTo(hoodPos) < 2.5) state.nearHood = true;
                }
                if (v.userData.trunk) {
                     const trunkPos = v.userData.trunk.getWorldPosition(new THREE.Vector3());
                     if (player.group.position.distanceTo(trunkPos) < 2.5) state.nearTrunk = true;
                }
            });
        }
        return state;
    }
};

window.selectClass = (className) => GameActions.selectClass(className);
window.craftItem = (type) => GameActions.craftItem(type);