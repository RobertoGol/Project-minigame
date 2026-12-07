// combat.js - Система боя и лута
const CombatSystem = {
    damageEnemy: function(enemy, amount, isCrit = false) {
        if (!enemy.userData.hp) enemy.userData.hp = 100;
        if (!enemy.userData.maxHp) enemy.userData.maxHp = 100; 

        let finalDamage = amount;
        if (isCrit) finalDamage *= 2;
        
        enemy.userData.hp -= finalDamage;
        
        if (enemy.material) {
            enemy.material.color.setHex(0xff0000);
            setTimeout(() => { if (enemy.material) enemy.material.color.setHex(0x9e3636); }, 150);
        }

        const hpPercent = Math.max(0, (enemy.userData.hp / enemy.userData.maxHp) * 100);
        const hpBar = document.getElementById('enemy-hp-fill');
        const hpBarContainer = document.getElementById('enemy-hp-bar');
        
        if (hpBar && hpBarContainer) {
            hpBar.style.width = hpPercent + '%';
            hpBarContainer.style.display = 'block'; 
        }

        if (enemy.userData.hp <= 0) {
            const deathPosition = enemy.position.clone();

            enemy.visible = false; 
            enemy.position.set(10, 0, 10); 
            enemy.userData.hp = enemy.userData.maxHp;
            
            if (typeof EnemyAI !== 'undefined') {
                EnemyAI.init(enemy); 
            }

            // --- Вызов менеджера лута ---
            if (typeof LootManager !== 'undefined') {
                LootManager.spawnRandomLoot(deathPosition);
            }

            setTimeout(() => { 
                if (enemy) enemy.visible = true; 
            }, 5000);
        }
    },

    damagePlayer: function(amount) {
        GAME_STATE.hp -= amount;
        document.body.style.backgroundColor = 'rgba(255, 0, 0, 0.3)';
        setTimeout(() => { document.body.style.backgroundColor = ''; }, 100);

        if (GAME_STATE.hp < 0) GAME_STATE.hp = 0;
        const hpVal = document.getElementById('hp-val');
        if (hpVal) hpVal.innerText = Math.floor(GAME_STATE.hp);

        if (GAME_STATE.hp <= 0) {
            alert('ВЫ ПОГИБЛИ! (Возрождение в лагере...)');
            GAME_STATE.hp = GAME_STATE.maxHp;
            if (hpVal) hpVal.innerText = GAME_STATE.hp;
            
            if (window.playerRef && window.playerRef.group) {
                window.playerRef.group.position.set(0, 0, 0);
            }
        }
    }
};