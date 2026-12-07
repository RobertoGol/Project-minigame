// vehicles/tank.js
function createTankModel() {
    const group = new THREE.Group();
    const mat = new THREE.MeshStandardMaterial({ color: VEHICLES.tank.color });

    const base = new THREE.Mesh(new THREE.BoxGeometry(3, 1.2, 4.5), mat);
    base.position.y = 0.6; base.castShadow = true;
    const turret = new THREE.Mesh(new THREE.BoxGeometry(1.5, 0.8, 2), new THREE.MeshStandardMaterial({ color: 0x333333 }));
    turret.position.set(0, 1.6, 0); turret.castShadow = true;
    
    group.add(base, turret);
    return group;
}