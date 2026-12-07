// vehicles/car.js
function createCarModel() {
    const group = new THREE.Group();
    const mat = new THREE.MeshStandardMaterial({ color: VEHICLES.car.color });

    const body = new THREE.Mesh(new THREE.BoxGeometry(2.2, 0.9, 4.2), mat);
    body.position.y = 0.7; body.castShadow = true;
    const cabin = new THREE.Mesh(new THREE.BoxGeometry(1.8, 0.7, 2.0), new THREE.MeshStandardMaterial({ color: 0x222222 }));
    cabin.position.set(0, 1.4, -0.2); cabin.castShadow = true;
    
    group.add(body, cabin);
    return group;
}