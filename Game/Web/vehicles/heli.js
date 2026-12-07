// vehicles/heli.js
function createHeliModel() {
    const group = new THREE.Group();
    const mat = new THREE.MeshStandardMaterial({ color: VEHICLES.heli.color });

    const body = new THREE.Mesh(new THREE.BoxGeometry(1.5, 1.5, 3), mat);
    body.position.y = 1; body.castShadow = true;
    const rotor = new THREE.Mesh(new THREE.BoxGeometry(6, 0.1, 0.3), new THREE.MeshStandardMaterial({ color: 0x888888 }));
    rotor.position.y = 2.5;
    
    group.add(body, rotor);
    group.userData.rotor = rotor; // Для анимации
    return group;
}