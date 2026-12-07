// locationManager.js - Менеджер локаций
const LocationManager = {
    currentLocation: null,
    registry: {},

    register: function(id, builderFunction) {
        this.registry[id] = builderFunction;
    },

    // locationManager.js
    load: function(scene, locationId) {
        // 1. Удаляем старую карту (вместе со всеми декорациями и NPC)
        if (this.currentLocation) {
            scene.remove(this.currentLocation);
            this.currentLocation = null;
        }

        // 2. Очищаем лут и декорации
        if (typeof LootManager !== 'undefined') {
            LootManager.activeLoot.forEach(loot => { if (loot.parent) loot.parent.remove(loot); });
            LootManager.activeLoot = [];
        }
        if (typeof DecorManager !== 'undefined') {
            DecorManager.clear();
        }

        // 3. Создаем контейнер для новой карты
        this.currentLocation = new THREE.Group();
        this.currentLocation.name = `Location_${locationId}`;

        if (this.registry[locationId]) {
            this.registry[locationId](this.currentLocation);
            scene.add(this.currentLocation);
            return this.currentLocation.userData;
        } else {
            console.error(`Локация "${locationId}" не найдена!`);
            return null;
        }
    }
};