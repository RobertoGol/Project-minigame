// enemy.js - Искусственный интеллект
const EnemyAI = {
    enemy: null,
    state: 'PATROL',
    patrolAngle: 0,
    limbs: { leftArm: 50, rightArm: 50, leftLeg: 50, rightLeg: 50 }, // HP конечностей

    init: function(enemyMesh) {
        this.enemy = enemyMesh;
        this.enemy.userData.hp = 100;
        this.enemy.userData.maxHp = 100;
        this.enemy.position.set(10, 0, 10);
        
        // Сброс конечностей при респавне
        this.limbs = { leftArm: 50, rightArm: 50, leftLeg: 50, rightLeg: 50 };
    },

    // Обработка урона с учетом зоны
    takeDamage: function(amount, zone) {
        if (zone === 'torso') {
            CombatSystem.damageEnemy(this.enemy, amount);
        } 
        else if (zone === 'arms') {
            // Выбираем случайную руку
            const arm = Math.random() > 0.5 ? 'leftArm' : 'rightArm';
            this.limbs[arm] -= amount;
            
            if (this.limbs[arm] <= 0) {
                this.limbs[arm] = 0;
                alert(`[V.A.T.S.] Вы отстрелили ${arm === 'leftArm' ? 'левую' : 'правую'} руку врага! Урон врага снижен.`);
            } else {
                CombatSystem.damageEnemy(this.enemy, amount * 0.5); // 50% урона в торс
            }
        } 
        else if (zone === 'legs') {
            const leg = Math.random() > 0.5 ? 'leftLeg' : 'rightLeg';
            this.limbs[leg] -= amount;
            
            if (this.limbs[leg] <= 0) {
                this.limbs[leg] = 0;
                alert(`[V.A.T.S.] Вы отстрелили ${leg === 'leftLeg' ? 'левую' : 'правую'} ногу врага! Скорость снижена.`);
            } else {
                CombatSystem.damageEnemy(this.enemy, amount * 0.5);
            }
        }
    },

    update: function(dt, player, gameState) {
        if (this.enemy && this.enemy.visible) {
            const distToPlayer = this.enemy.position.distanceTo(player.group.position);
            let detectRadius = 8;
            
            if (gameState.isCrouching && player.classData?.stealthMult) detectRadius *= player.classData.stealthMult;
            if (gameState.isCombatMode) detectRadius = 20;

            if (this.state === 'PATROL') {
                this.patrolAngle += dt * 0.5;
                this.enemy.position.x = 10 + Math.cos(this.patrolAngle) * 5;
                this.enemy.position.z = 10 + Math.sin(this.patrolAngle) * 5;
                
                if (distToPlayer < detectRadius) {
                    this.state = 'CHASE';
                    document.getElementById('stealth-indicator').innerText = '[ОПАСНОСТЬ]';
                    document.getElementById('stealth-indicator').style.color = '#ff0000';
                }
            } 
            else if (this.state === 'CHASE') {
                // Скорость зависит от ног
                let speed = 3 * dt;
                if (this.limbs.leftLeg <= 0 || this.limbs.rightLeg <= 0) speed *= 0.4; // Хромает

                const dir = new THREE.Vector3().subVectors(player.group.position, this.enemy.position).normalize();
                this.enemy.position.addScaledVector(dir, speed);
                this.enemy.lookAt(player.group.position);
                
                if (distToPlayer < 2.0) {
                    if (!this.enemy.userData.lastAttack || Date.now() - this.enemy.userData.lastAttack > 1000) {
                        this.enemy.userData.lastAttack = Date.now();
                        
                        // Урон зависит от рук
                        let dmg = 10; 
                        if (this.limbs.leftArm <= 0 || this.limbs.rightArm <= 0) dmg = 4; // Бьет слабее
                        if (GAME_STATE.playerClass === 'guardian') dmg *= 0.5;
                        
                        CombatSystem.damagePlayer(dmg);
                    }
                }
                
                if (distToPlayer > detectRadius * 1.5) {
                    this.state = 'PATROL';
                    document.getElementById('stealth-indicator').innerText = '[СКРЫТ]';
                    document.getElementById('stealth-indicator').style.color = '#66ff66';
                }
            }
        }

        // Танк с ИИ (оставляем как было)
        if (VehicleManager.vehicles) {
            VehicleManager.vehicles.forEach(v => {
                if (v.userData.type === 'tank' && GAME_STATE.currentVehicle !== v) {
                    const distToTank = v.position.distanceTo(player.group.position);
                    if (distToTank < 15 && distToTank > 3) {
                        const dir = new THREE.Vector3().subVectors(player.group.position, v.position).normalize();
                        v.position.addScaledVector(dir, 4 * dt);
                        v.lookAt(player.group.position);
                    }
                    if (distToTank <= 3) {
                        if (!v.userData.lastAttack || Date.now() - v.userData.lastAttack > 1500) {
                            v.userData.lastAttack = Date.now();
                            CombatSystem.damagePlayer(15);
                            document.body.style.backgroundColor = 'rgba(255, 100, 0, 0.4)';
                            setTimeout(() => { document.body.style.backgroundColor = ''; }, 100);
                        }
                    }
                }
            });
        }
    }
};