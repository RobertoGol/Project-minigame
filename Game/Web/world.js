// world.js
let currentWorldObjects = {};

function createWorld(scene) {
    // Загружаем лагерь
    currentWorldObjects = LocationManager.load(scene, 'camp');

    // Спавним технику
    VehicleManager.spawn(scene, 'car', -4.5, 5.5);
    VehicleManager.spawn(scene, 'bike', 0, 5.5);
    VehicleManager.spawn(scene, 'tank', 4.5, 5.5);
    VehicleManager.spawn(scene, 'heli', 10, 5.5);

    // Создаем врага (красный куб)
    const enemy = new THREE.Mesh(
        new THREE.BoxGeometry(1, 2, 1), 
        new THREE.MeshStandardMaterial({ color: 0x9e3636 })
    );
    enemy.position.set(10, 1, 10); // Поднимаем над землей
    scene.add(enemy);
    
    // Инициализируем ИИ
    EnemyAI.init(enemy);

    // Функция телепорта
    window.changeLocation = function(locationId) {
        currentWorldObjects = LocationManager.load(scene, locationId);
        if (currentWorldObjects) {
            if (window.playerRef) {
                window.playerRef.group.position.copy(currentWorldObjects.spawnPoint);
            }
            if (currentWorldObjects.lootPoints && typeof LootManager !== 'undefined') {
                currentWorldObjects.lootPoints.forEach(point => {
                    const pos = new THREE.Vector3(point.x, 0, point.z);
                    LootManager.spawnItem(point.id, pos);
                });
            }
            console.log(`Загружена локация: ${currentWorldObjects.name}`);
        }
    };

    return { 
        get workbench() { return currentWorldObjects.workbench; },
        get scrapNode() { return currentWorldObjects.scrapNode; },
        enemy: enemy
    };
}