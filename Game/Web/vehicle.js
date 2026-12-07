// vehicle.js - Управление транспортом
const Vehicle = {
    update: function(dt, keys, playerGroup) {
        // Анимация деталей (винты) через менеджер
        VehicleManager.update(dt);

        if (!GAME_STATE.isDriving || !GAME_STATE.currentVehicle) return;

        const current = GAME_STATE.currentVehicle;
        const cfg = VEHICLES[GAME_STATE.vehicleType];
        if (!cfg) return;

        let moveX = 0, moveZ = 0;
        if (keys['KeyW']) moveZ -= 1;
        if (keys['KeyS']) moveZ += 1;
        if (keys['KeyA']) moveX -= 1;
        if (keys['KeyD']) moveX += 1;
        
        if (moveZ !== 0) {
            const dir = new THREE.Vector3(0, 0, moveZ).applyAxisAngle(new THREE.Vector3(0, 1, 0), current.rotation.y);
            current.position.addScaledVector(dir, cfg.speed * dt);
        }
        
        if (moveX !== 0) {
            current.rotation.y += moveX * cfg.turnSpeed * dt;
        }

        if (cfg.canFly) {
            if (keys['Space']) current.position.y += 10 * dt;
            if (keys['ShiftLeft']) current.position.y = Math.max(0.2, current.position.y - 10 * dt);
        } else {
            current.position.y = 0.2;
        }
        
        playerGroup.position.copy(current.position);
    }
};