// player.js - Физика и движение персонажа
function createPlayer(scene) {
  const group = new THREE.Group();

  // Тело (зеленый цилиндр)
  const bodyMesh = new THREE.Mesh(new THREE.CylinderGeometry(0.35, 0.35, 1.2, 8), new THREE.MeshStandardMaterial({ color: 0x4a6b48 }));
  bodyMesh.position.y = 0.7; bodyMesh.castShadow = true;
  
  // Голова (коричневый куб)
  const headMesh = new THREE.Mesh(new THREE.BoxGeometry(0.45, 0.45, 0.45), new THREE.MeshStandardMaterial({ color: 0xd9a773 }));
  headMesh.position.y = 1.55; headMesh.castShadow = true;
  
  // Визор (желтый)
  const visor = new THREE.Mesh(new THREE.BoxGeometry(0.35, 0.15, 0.15), new THREE.MeshStandardMaterial({ color: 0xffaa00 }));
  visor.position.set(0, 1.58, 0.2);
  
  group.add(bodyMesh, headMesh, visor);
  
  // ВАЖНО: Добавляем группу в сцену
  scene.add(group);

  // Кольцо радиуса атаки (V.A.T.S.)
  const rangeRing = new THREE.Mesh(new THREE.RingGeometry(0.1, CONFIG.combatMoveRadius, 48), new THREE.MeshBasicMaterial({ color: 0xffcc00, side: THREE.DoubleSide, transparent: true, opacity: 0.3 }));
  rangeRing.rotation.x = -Math.PI / 2; rangeRing.position.y = 0.04; rangeRing.visible = false;
  group.add(rangeRing);

  let velocityY = 0;
  let isGrounded = true;
  
  function update(dt, keys, world) {
     // Если мы за рулем
    if (GAME_STATE.isDriving) {
      Vehicle.update(dt, keys, group);
      return;
    }

    let moveX = 0, moveZ = 0;
    if (keys['KeyW']) moveZ -= 1;
    if (keys['KeyS']) moveZ += 1;
    if (keys['KeyA']) moveX -= 1;
    if (keys['KeyD']) moveX += 1;

    const isMoving = (moveX !== 0 || moveZ !== 0);
    let wantsRun = (keys['ShiftLeft'] || keys['ShiftRight']) && isMoving && GAME_STATE.ap > 1;

    if (wantsRun && GAME_STATE.isCrouching) toggleCrouch();

    let currentSpeed = CONFIG.walkSpeed;
    if (GAME_STATE.isCrouching) currentSpeed = CONFIG.crouchSpeed;
    else if (wantsRun) {
      currentSpeed = CONFIG.runSpeed;
      GAME_STATE.ap = Math.max(0, GAME_STATE.ap - 18 * dt);
    } else {
      GAME_STATE.ap = Math.min(100, GAME_STATE.ap + 12 * dt);
    }

    if (isMoving) {
      const inputVec = new THREE.Vector3(moveX, 0, moveZ).normalize();
      inputVec.applyAxisAngle(new THREE.Vector3(0, 1, 0), CONFIG.camAngle);
      group.position.addScaledVector(inputVec, currentSpeed * dt);
      group.rotation.y = Math.atan2(inputVec.x, inputVec.z);
    }

    if (!isGrounded) {
      group.position.y += velocityY * dt;
      velocityY -= CONFIG.gravity * dt;
      if (group.position.y <= 0) { group.position.y = 0; velocityY = 0; isGrounded = true; }
    }
  }

  function toggleCrouch() {
    GAME_STATE.isCrouching = !GAME_STATE.isCrouching;
    const stealthEl = document.getElementById('stealth-indicator');
    if (GAME_STATE.isCrouching) {
      bodyMesh.scale.y = 0.55; bodyMesh.position.y = 0.4; headMesh.position.y = 0.95;
      stealthEl.style.display = 'block';
    } else {
      bodyMesh.scale.y = 1.0; bodyMesh.position.y = 0.7; headMesh.position.y = 1.55;
      stealthEl.style.display = 'none';
    }
  }

  function jump() {
    if (isGrounded && !GAME_STATE.isDriving) {
      if (GAME_STATE.isCrouching) toggleCrouch();
      velocityY = CONFIG.jumpForce; isGrounded = false;
    }
  }

  // Сохраняем ссылку для других модулей
  window.playerRef = { group: group };
  return { group, rangeRing, jump, toggleCrouch, update };
}