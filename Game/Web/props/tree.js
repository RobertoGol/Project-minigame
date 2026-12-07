// props/tree.js
DecorManager.register('tree', function(options) {
    const scale = options.scale || 1;
    const isDead = options.dead || false;
    const group = new THREE.Group();
    
    // Ствол
    const trunkColor = isDead ? 0x222222 : 0x5d4037;
    const trunkMat = MaterialManager.createToonMaterial(trunkColor);
    const trunk = new THREE.Mesh(new THREE.CylinderGeometry(0.2 * scale, 0.3 * scale, 2 * scale, 8), trunkMat);
    trunk.position.y = 1 * scale;
    trunk.castShadow = true;
    group.add(trunk);

    // Крона (если дерево не мертвое)
    if (!isDead) {
        const leafMat = MaterialManager.createToonMaterial(0x2e7d32);
        const leaves1 = new THREE.Mesh(new THREE.SphereGeometry(1 * scale, 8, 8), leafMat);
        leaves1.position.y = 2.5 * scale;
        leaves1.castShadow = true;
        
        const leaves2 = new THREE.Mesh(new THREE.SphereGeometry(0.8 * scale, 8, 8), leafMat);
        leaves2.position.set(0.5 * scale, 2.2 * scale, 0.5 * scale);
        leaves2.castShadow = true;
        
        group.add(leaves1, leaves2);
    } else {
        // Ветки для мертвого дерева
        const branchMat = MaterialManager.createToonMaterial(0x222222);
        const branch = new THREE.Mesh(new THREE.BoxGeometry(0.1 * scale, 1 * scale, 0.1 * scale), branchMat);
        branch.position.set(0.5 * scale, 1.8 * scale, 0);
        branch.rotation.z = Math.PI / 4;
        group.add(branch);
    }

    return group;
});