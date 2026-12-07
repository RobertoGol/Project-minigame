// vehicles/bike.js
function createBikeModel() {
    const group = new THREE.Group();
    
    // Основные материалы
    const mat = new THREE.MeshStandardMaterial({ color: VEHICLES.bike.color, roughness: 0.6 });
    const metalMat = new THREE.MeshStandardMaterial({ color: 0x888888, metalness: 0.8, roughness: 0.2 });
    const darkMat = new THREE.MeshStandardMaterial({ color: 0x111111 });

    // 1. Рама / Кузов
    const body = new THREE.Mesh(new THREE.BoxGeometry(0.4, 0.4, 1.8), mat);
    body.position.y = 0.6;
    body.castShadow = true;

    // 2. Бензобак (чуть выше)
    const tank = new THREE.Mesh(new THREE.BoxGeometry(0.45, 0.3, 0.6), mat);
    tank.position.set(0, 0.85, -0.3);
    tank.castShadow = true;

    // 3. Сиденье (сзади)
    const seat = new THREE.Mesh(new THREE.BoxGeometry(0.35, 0.15, 0.6), darkMat);
    seat.position.set(0, 0.85, 0.3);
    seat.castShadow = true;

    // 4. Колеса (цилиндры, повернутые на бок)
    const wheelGeo = new THREE.CylinderGeometry(0.3, 0.3, 0.1, 12);
    wheelGeo.rotateZ(Math.PI / 2); // Кладем колесо на бок

    const frontWheel = new THREE.Mesh(wheelGeo, metalMat);
    frontWheel.position.set(0, 0.3, -0.9);
    frontWheel.castShadow = true;

    const rearWheel = new THREE.Mesh(wheelGeo, metalMat);
    rearWheel.position.set(0, 0.3, 0.9);
    rearWheel.castShadow = true;

    // 5. Руль
    const handlebar = new THREE.Mesh(new THREE.BoxGeometry(0.8, 0.05, 0.05), metalMat);
    handlebar.position.set(0, 1.0, -0.7);

    // Собираем все детали
    group.add(body, tank, seat, frontWheel, rearWheel, handlebar);
    
    return group;
}