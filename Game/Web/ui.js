// ui.js - Управление интерфейсом и камерой
const UI = {
    // Обновление полосок HP, MP, AP и Хлама
    updateStats: function() {
        document.getElementById('hp-val').innerText = Math.floor(GAME_STATE.hp);
        document.getElementById('mp-val').innerText = Math.floor(GAME_STATE.mp);
        document.getElementById('ap-val').innerText = Math.floor(GAME_STATE.ap);
        document.getElementById('scrap-val').innerText = ItemManager.get('scrap'); // Берем хлам из менеджера
        
        // Обновляем статы выживания
        const radsEl = document.getElementById('rads-val');
        const hungerEl = document.getElementById('hunger-val');
        const thirstEl = document.getElementById('thirst-val');
        
        if (radsEl) radsEl.innerText = Math.floor(GAME_STATE.rads);
        if (hungerEl) hungerEl.innerText = Math.floor(GAME_STATE.hunger);
        if (thirstEl) thirstEl.innerText = Math.floor(GAME_STATE.thirst);
        
        // Обновляем максимальное HP в UI (с учетом радиации)
        const radPenalty = (GAME_STATE.rads / GAME_STATE.maxRads) * (GAME_STATE.baseMaxHp || 100);
        const effectiveMaxHp = Math.max(10, (GAME_STATE.baseMaxHp || 100) - radPenalty);
        document.getElementById('max-hp').innerText = Math.floor(effectiveMaxHp);
    },

    // Управление камерой (следит за игроком или машиной)
    updateCamera: function(player, camera) {
        const camDist = GAME_STATE.isDriving ? (VEHICLES[GAME_STATE.vehicleType].canFly ? 60 : 40) : 30;
        
        camera.position.x = player.group.position.x + Math.sin(CONFIG.camAngle) * Math.cos(CONFIG.camPitch) * camDist;
        camera.position.z = player.group.position.z + Math.cos(CONFIG.camAngle) * Math.cos(CONFIG.camPitch) * camDist;
        camera.position.y = player.group.position.y + Math.sin(CONFIG.camPitch) * camDist;
        
        camera.lookAt(player.group.position.x, player.group.position.y + 1, player.group.position.z);
    },

    // Показ и скрытие кнопки [F] с нужным текстом
    updateInteractButton: function(state, carParts) {
        const interactBtn = document.getElementById('interact-btn');
        
        if (GAME_STATE.isDriving || state.nearWorkbench || state.nearScrap || state.nearLoot || state.nearHood || state.nearTrunk || state.nearDoor) {
            interactBtn.style.display = 'inline-block';
            
            if (GAME_STATE.isDriving) interactBtn.innerText = '[F] Выйти из машины';
            else if (state.nearLoot) interactBtn.innerText = '[F] Подобрать лут';
            else if (state.nearHood) {
                interactBtn.innerText = carParts > 0 ? `[F] Установить деталь (${carParts})` : '[F] Осмотреть капот';
            }
            else if (state.nearTrunk) interactBtn.innerText = `[F] Открыть багажник`;
            else if (state.nearDoor) interactBtn.innerText = '[F] Сесть за руль';
            else if (state.nearWorkbench) interactBtn.innerText = '[F] Открыть Верстак';
            else if (state.nearScrap) interactBtn.innerText = '[F] Собрать хлам';
        } else {
            interactBtn.style.display = 'none';
        }
    },

    // Проекция 3D-позиции врага на 2D-экран для полоски HP
    updateEnemyHpBar: function(enemy, camera) {
        if (!enemy) return;
        
        const enemyPos = enemy.position.clone();
        enemyPos.y += 2.5; // Поднимаем над головой
        enemyPos.project(camera); // Переводим 3D в 2D экранные координаты
        
        const x = (enemyPos.x * 0.5 + 0.5) * window.innerWidth;
        const y = (-enemyPos.y * 0.5 + 0.5) * window.innerHeight;
        
        const hpBar = document.getElementById('enemy-hp-bar');
        hpBar.style.left = (x - 30) + 'px'; // Центрируем
        hpBar.style.top = (y - 20) + 'px';
    }
};