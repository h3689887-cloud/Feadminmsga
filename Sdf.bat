@echo off
title FPV DRONE SWILL
python -c "
import pygame, sys, math, random, os
from pygame.locals import *

pygame.init()
W, H = 800, 600
screen = pygame.display.set_mode((W, H), RESIZABLE)
pygame.display.set_caption('FPV DRONE - SWILL WAY')
clock = pygame.time.Clock()

# 3D камера
cam_x, cam_y, cam_z = 0, 2, -5
rot_x, rot_y = 0, 0

# Дрон
drone_x, drone_y, drone_z = 0, 1, 0
speed = 0.03
vx = vy = vz = 0

# Цели (люди и ПВО)
targets = []
for _ in range(8):
    targets.append([random.uniform(-8,8), 0.2, random.uniform(-8,8), random.choice(['human','pvo'])])

# Спавн (стартовая стойка)
spawn_x, spawn_y, spawn_z = 0, 0.5, 0

# Взрыватель: леска, болт, электроконтакт, радио
fuse_types = ['леска', 'болт', 'электроконтакт', 'радио']
fuse = random.choice(fuse_types)

# Состояние
exploded = False
explode_timer = 0
respawn_timer = 0
score = 0

def project_point(x,y,z):
    # простой 3D->2D без матриц, для наглядности
    dx = x - cam_x
    dy = y - cam_y
    dz = z - cam_z
    # поворот по Y
    cosy = math.cos(rot_y)
    siny = math.sin(rot_y)
    dx2 = dx*cosy - dz*siny
    dz2 = dx*siny + dz*cosy
    # поворот по X
    cosx = math.cos(rot_x)
    sinx = math.sin(rot_x)
    dy2 = dy*cosx - dz2*sinx
    dz3 = dy*sinx + dz2*cosx
    if dz3 < 0.1: dz3 = 0.1
    f = 200 / dz3
    sx = W//2 + int(dx2 * f)
    sy = H//2 - int(dy2 * f)
    return (sx, sy, int(dz3*10))

# Главный цикл
running = True
while running:
    screen.fill((30,40,70))
    for e in pygame.event.get():
        if e.type == QUIT: running = False
        if e.type == KEYDOWN:
            if e.key == K_ESCAPE: running = False
            if e.key == K_r:  # респавн принудительно
                drone_x, drone_y, drone_z = spawn_x, spawn_y, spawn_z
                vx=vy=vz=0
                exploded=False
                fuse = random.choice(fuse_types)
        if e.type == MOUSEBUTTONDOWN:  # клик по экрану (телефон тап) - взрыв
            if not exploded and abs(drone_x)<10 and abs(drone_z)<10:
                exploded=True
                fuse = random.choice(fuse_types)
                explode_timer=30

    # Управление с телефона (клавиши или эмуляция сенсора)
    keys = pygame.key.get_pressed()
    # газ/тормоз - W/S или вверх/вниз
    if keys[K_w] or keys[K_UP]: vy = -speed*0.5
    elif keys[K_s] or keys[K_DOWN]: vy = speed*0.5
    else: vy *= 0.9
    # крен/рыскание - A/D или влево/вправо
    if keys[K_a] or keys[K_LEFT]: vx = -speed
    elif keys[K_d] or keys[K_RIGHT]: vx = speed
    else: vx *= 0.9
    # высота - Q/E
    if keys[K_q]: vz = -speed*0.3
    elif keys[K_e]: vz = speed*0.3
    else: vz *= 0.9
    # дополнительно: пробел - взрыв (для ПК)
    if keys[K_SPACE] and not exploded and abs(drone_x)<10 and abs(drone_z)<10:
        exploded=True
        fuse = random.choice(fuse_types)
        explode_timer=30

    # Движение дрона с инерцией
    if not exploded:
        drone_x += vx
        drone_y += vy
        drone_z += vz
        # границы поля
        if drone_x > 10: drone_x = -10
        if drone_x < -10: drone_x = 10
        if drone_z > 10: drone_z = -10
        if drone_z < -10: drone_z = 10
        if drone_y < 0.3: drone_y = 0.3
        if drone_y > 5: drone_y = 5
    else:
        explode_timer -= 1
        if explode_timer <=0:
            # поиск цели в радиусе 2.0
            for t in targets:
                dx = t[0]-drone_x
                dz = t[2]-drone_z
                if dx*dx+dz*dz < 4.0:
                    targets.remove(t)
                    score += 1
                    break
            exploded=False
            respawn_timer=20

    if respawn_timer>0:
        respawn_timer -= 1
        if respawn_timer==0:
            drone_x, drone_y, drone_z = spawn_x, spawn_y, spawn_z
            vx=vy=vz=0
            fuse = random.choice(fuse_types)

    # Камера следит за дроном с отставанием
    cam_x += (drone_x - cam_x)*0.05
    cam_y += (drone_y - cam_y)*0.05 + 0.5
    cam_z += (drone_z - cam_z)*0.05 + 2.0
    rot_y = math.atan2(drone_x - cam_x, drone_z - cam_z)

    # Отрисовка 3D-объектов
    # Земля (сетка)
    for i in range(-10,11,2):
        p1 = project_point(i,0,-10)
        p2 = project_point(i,0,10)
        pygame.draw.line(screen, (100,130,100), p1, p2, 1)
        p1 = project_point(-10,0,i)
        p2 = project_point(10,0,i)
        pygame.draw.line(screen, (100,130,100), p1, p2, 1)

    # Стойка спавна
    sx, sy, _ = project_point(spawn_x,0,spawn_z)
    pygame.draw.circle(screen, (200,200,0), (sx, sy), 8, 2)

    # Цели
    for t in targets:
        tx, ty, tz = t[0], t[1]+0.3, t[2]
        px, py, _ = project_point(tx,ty,tz)
        color = (255,50,50) if t[3]=='human' else (255,200,50)
        pygame.draw.circle(screen, color, (px, py), 6)
        # имя
        font = pygame.font.SysFont(None, 16)
        txt = font.render(t[3], True, (255,255,255))
        screen.blit(txt, (px-10, py-20))

    # Дрон (FPV вид - рисуем прицел и HUD)
    cx, cy, _ = project_point(drone_x, drone_y+0.2, drone_z)
    pygame.draw.circle(screen, (0,255,0), (cx, cy), 5)
    pygame.draw.line(screen, (0,255,0), (cx-15, cy), (cx+15, cy), 2)
    pygame.draw.line(screen, (0,255,0), (cx, cy-15), (cx, cy+15), 2)

    # HUD
    font = pygame.font.SysFont(None, 24)
    screen.blit(font.render(f'Высота: {drone_y:.1f}', True, (200,200,200)), (10,10))
    screen.blit(font.render(f'Взрыватель: {fuse}', True, (255,200,100)), (10,35))
    screen.blit(font.render(f'Счёт: {score}', True, (100,255,100)), (10,60))
    if exploded:
        screen.blit(font.render('*** ВЗРЫВ ***', True, (255,0,0)), (W//2-60, 30))
    if respawn_timer>0:
        screen.blit(font.render('РЕСПАВН...', True, (0,200,255)), (W//2-50, 60))

    # Управление для телефона (подсказка)
    font_s = pygame.font.SysFont(None, 18)
    screen.blit(font_s.render('Сенсор: тап по экрану - взрыв', True, (150,150,200)), (10, H-40))
    screen.blit(font_s.render('Газ/крен/высота - стилус или клавиши', True, (150,150,200)), (10, H-20))

    pygame.display.flip()
    clock.tick(60)

pygame.quit()
"
pause
