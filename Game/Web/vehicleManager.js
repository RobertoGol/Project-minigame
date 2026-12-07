// vehicleManager.js - Менеджер парка техники
const VehicleManager = {
    vehicles: [],
    
    // Регистрация конструкторов
    registry: {
        'car': createCarModel,
        'tank': createTankModel,
        'heli': createHeliModel,
        'bike': createBikeModel
    },

    spawn: function(scene, type, x, z) {
        if (!this.registry[type]) {
            console.warn(`Неизвестный тип техники: ${type}`);
            return null;
        }

        const model = this.registry[type]();
        model.position.set(x, 0.2, z);
        scene.add(model);

        // Добавляем точку двери
        const door = new THREE.Object3D();
        door.position.set(-1.5, 0, 0);
        model.add(door);

        model.userData.type = type;
        model.userData.door = door;

        this.vehicles.push(model);
        return model;
    },

    update: function(dt) {
        // Анимация винтов вертолетов
        this.vehicles.forEach(v => {
            if (v.userData.rotor) {
                v.userData.rotor.rotation.y += 20 * dt;
            }
        });
    }
};