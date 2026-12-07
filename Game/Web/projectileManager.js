// projectileManager.js - Менеджер снарядов
const ProjectileManager = {
    projectiles: [],

    spawn: function(startPos, targetPos, damage, color, targetZone = 'torso') {
        const mesh = new THREE.Mesh(
            new THREE.SphereGeometry(0.15, 8, 8),
            new THREE.MeshBasicMaterial({ color: color || 0xffff00 })
        );
        mesh.position.copy(startPos);
        window.sceneRef.add(mesh);

        const dir = new THREE.Vector3().subVectors(targetPos, startPos).normalize();

        this.projectiles.push({
            mesh: mesh,
            direction: dir,
            speed: 35,
            damage: damage,
            lifeTime: 2.0,
            targetZone: targetZone // <-- Запоминаем зону
        });
    },

    update: function(dt, enemy) {
        for (let i = this.projectiles.length - 1; i >= 0; i--) {
            const p = this.projectiles[i];
            
            p.mesh.position.addScaledVector(p.direction, p.speed * dt);
            p.lifeTime -= dt;

            let hit = false;
            if (enemy && enemy.visible) {
                const distToEnemy = p.mesh.position.distanceTo(enemy.position);
                if (distToEnemy < 1.2) {
                    // Передаем зону попадания во врага
                    EnemyAI.takeDamage(p.damage, p.targetZone); 
                    hit = true;
                }
            }

            if (hit || p.lifeTime <= 0) {
                window.sceneRef.remove(p.mesh);
                this.projectiles.splice(i, 1);
            }
        }
    }
};