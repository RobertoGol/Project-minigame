// vatsManager.js - Система V.A.T.S.
const VatsManager = {
    isActive: false,

    toggle: function() {
        if (!GAME_STATE.playerClass) return;
        
        this.isActive = !this.isActive;
        GAME_STATE.isCombatMode = this.isActive; // Замедляем время в main.js
        document.getElementById('vats-overlay').style.display = this.isActive ? 'flex' : 'none';
        
        // Обновляем шанс попадания
        if (this.isActive && window.playerRef && window.worldRef.enemy) {
            const dist = window.playerRef.group.position.distanceTo(window.worldRef.enemy.position);
            const chance = Math.max(10, Math.floor(100 - (dist * 3)));
            document.getElementById('vats-chance').innerText = chance;
        }
    },

    // Выстрел по выбранной зоне
    shoot: function(zone) {
        const enemy = window.worldRef.enemy;
        if (!enemy || !enemy.visible) return;

        const player = window.playerRef;
        const distToEnemy = player.group.position.distanceTo(enemy.position);
        
        // 1. Проверка AP
        if (GAME_STATE.ap < 20) {
            alert('Недостаточно AP!');
            return;
        }
        GAME_STATE.ap -= 20;
        UI.updateStats();

        // 2. Расчет шанса
        const hitChance = Math.max(10, Math.floor(100 - (distToEnemy * 3)));
        const isHit = Math.random() * 100 < hitChance;

        if (!isHit) {
            alert(`[V.A.T.S.] Промах по зоне: ${zone}!`);
            return;
        }

        // 3. Если попали - выпускаем снаряд
        const weaponId = GAME_STATE.equippedWeapon;
        const weapon = WeaponManager.registry[weaponId] || { name: 'Кулак', damage: 10, projectileColor: 0xffff00 };
        
        const startPos = player.group.position.clone();
        startPos.y += 1.2;
        
        ProjectileManager.spawn(startPos, enemy.position.clone(), weapon.damage * 1.5, weapon.projectileColor || 0xffff00, zone);
        
        alert(`[V.A.T.S.] Выстрел в зону: ${zone}! (Шанс: ${hitChance}%)`);
        
        // Автоматически выходим из VATS после выстрела
        this.toggle(); 
    }
};