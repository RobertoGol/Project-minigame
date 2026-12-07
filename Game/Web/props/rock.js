// props/rock.js
DecorManager.register('rock', function(options) {
    const scale = options.scale || 1;
    const rockMat = MaterialManager.createToonMaterial(0x757575);
    
    const rock = new THREE.Mesh(new THREE.DodecahedronGeometry(0.8 * scale), rockMat);
    rock.position.y = 0.4 * scale;
    rock.rotation.set(Math.random(), Math.random(), Math.random());
    rock.castShadow = true;
    
    return rock;
});