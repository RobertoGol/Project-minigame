// lootManager.js - Менеджер спавна и управления лутом
const LootManager = {
    activeLoot: [], // Массив предметов на земле

    // Создать предмет на земле
    spawnItem: function(itemId, position) {
        // 1. Определяем цвет и размер в зависимости от типа
        let color = 0x888888; // Серый (по умолчанию)
        let size = 0.5;
        
        if (itemId === 'scrap') color = 0xaaaaaa;
        else if (itemId === 'stimpak') color = 0xff0000; // Красный стимпак
        else if (WeaponManager.registry[itemId]) {
            color = 0xffaa00; // Оранжевый для оружия
            size = 0.6;
        }

        // 2. Создаем 3D-модель
        const mesh = new THREE.Mesh(
            new THREE.BoxGeometry(size, size, size),
            new THREE.MeshStandardMaterial({ 
                color: color, 
                emissive: color, 
                emissiveIntensity: 0.5 // Легкое свечение
            })
        );
        mesh.position.copy(position);
        mesh.position.y = 0.3; // Чуть над землей
        mesh.castShadow = true;
        
        // Сохраняем ID предмета в меше
        mesh.userData.itemId = itemId;
        mesh.userData.isLoot = true;

        window.sceneRef.add(mesh);
        
        // 3. Добавляем в список активного лута
        this.activeLoot.push(mesh);
        return mesh;
    },

    // Заспавнить случайный лут (например, при смерти врага)
    spawnRandomLoot: function(position) {
        const roll = Math.random();
        
        if (roll < 0.4) {
            // 40% шанс - хлам
            this.spawnItem('scrap', position);
        } else if (roll < 0.7) {
            // 30% шанс - стимпак
            this.spawnItem('stimpak', position);
        } else if (roll < 0.9) {
            // 20% шанс - случайное оружие
            const weapons = Object.keys(WeaponManager.registry);
            const randomWeapon = weapons[Math.floor(Math.random() * weapons.length)];
            this.spawnItem(randomWeapon, position);
        } else {
            // 10% шанс - ничего не выпадает
            console.log("Враг не оставил лута.");
        }
    },

    // Найти ближайший лут для подбора
    getNearestLoot: function(playerPosition) {
        let nearest = null;
        let minDist = 2.5; // Радиус подбора

        this.activeLoot.forEach(loot => {
            const dist = playerPosition.distanceTo(loot.position);
            if (dist < minDist) {
                minDist = dist;
                nearest = loot;
            }
        });

        return nearest;
    },

    // Подобрать лут
    pickup: function(lootMesh) {
        if (!lootMesh) return;
        
        const itemId = lootMesh.userData.itemId;
        
        // Добавляем в инвентарь
        if (WeaponManager.registry[itemId]) {
            // Если это оружие, добавляем в инвентарь (нужно будет добавить логику хранения оружия)
            ItemManager.add(itemId, 1);
            alert(`Подобрано оружие: ${WeaponManager.registry[itemId].name}! (Нажмите 5-7, чтобы экипировать)`);
        } else {
            ItemManager.add(itemId, 1);
            alert(`Подобрано: ${ItemManager.registry[itemId]?.name || itemId}`);
        }

        // Удаляем из мира
        window.sceneRef.remove(lootMesh);
        this.activeLoot = this.activeLoot.filter(l => l !== lootMesh);
        
        UI.updateStats();
    }
};