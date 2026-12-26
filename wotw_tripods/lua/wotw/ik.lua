-- wotw/ik.lua
-- Процедурная кинематика ног: аналитический двухсуставный IK + замер земли.
-- Этот модуль общий (shared): сервер симулирует шаги и ставит стопы,
-- клиент по тем же формулам считает колени и рисует сегменты ног.
if WOTW and WOTW.IKLoaded then return end
WOTW = WOTW or {}
WOTW.IKLoaded = true

local UP = Vector(0, 0, 1)

--- Копия вектора, повёрнутого на угол. Vector:Rotate в GMod меняет вектор
--- на месте, поэтому оригинал из определений всегда копируем.
function WOTW.RotV(v, ang)
    local c = Vector(v)
    c:Rotate(ang)
    return c
end

--- Разница углов в градусах, свёрнутая к диапазону [-180, 180]
function WOTW.AngleDiff(a, b)
    local d = math.fmod(a - b + 540, 360) - 180
    return d
end

--- Плавно приблизить угол cur к target с ограничением скорости поворота
function WOTW.ApproachAngle(cur, target, maxDelta)
    local d = WOTW.AngleDiff(target, cur)
    if d > maxDelta then d = maxDelta end
    if d < -maxDelta then d = -maxDelta end
    return cur + d
end

function WOTW.ApproachNumber(cur, target, maxDelta)
    if cur < target - maxDelta then return cur + maxDelta end
    if cur > target + maxDelta then return cur - maxDelta end
    return target
end

function WOTW.SmoothStep(t)
    t = math.Clamp(t, 0, 1)
    return t * t * (3 - 2 * t)
end

--- Решение системы 3x3 (нормальные уравнения плоскости для подгонки
--- наклона корпуса под рельеф). Возвращает a, b, c или nil.
function WOTW.SolvePlane(pts)
    -- pts: массив {x=, y=, z=} локальных координат домашних точек стоп
    local n = #pts
    if n < 3 then return nil end
    local Sx, Sy, Sz, Sxx, Sxy, Syy, Sxz, Syz = 0, 0, 0, 0, 0, 0, 0, 0
    for i = 1, n do
        local p = pts[i]
        Sx = Sx + p.x
        Sy = Sy + p.y
        Sz = Sz + p.z
        Sxx = Sxx + p.x * p.x
        Sxy = Sxy + p.x * p.y
        Syy = Syy + p.y * p.y
        Sxz = Sxz + p.x * p.z
        Syz = Syz + p.y * p.z
    end
    -- Матрица нормальных уравнений
    local m11, m12, m13 = Sxx, Sxy, Sx
    local m21, m22, m23 = Sxy, Syy, Sy
    local m31, m32, m33 = Sx,  Sy,  n
    local r1, r2, r3 = Sxz, Syz, Sz

    -- Прямое решение по Крамеру (устойчивее для этой задачи)
    local det = m11 * (m22 * m33 - m23 * m32) - m12 * (m21 * m33 - m23 * m31) + m13 * (m21 * m32 - m22 * m31)
    if math.abs(det) < 1e-6 then return nil end
    local detA = r1 * (m22 * m33 - m23 * m32) - m12 * (r2 * m33 - m23 * r3) + m13 * (r2 * m32 - m22 * r3)
    local detB = m11 * (r2 * m33 - m23 * r3) - r1 * (m21 * m33 - m23 * m31) + m13 * (m21 * r3 - r2 * m31)
    local detC = m11 * (m22 * r3 - r2 * m32) - m12 * (m21 * r3 - r2 * m31) + r1 * (m21 * m32 - m22 * m31)
    return detA / det, detB / det, detC / det
end

--- Двухсуставный аналитический IK: бедро -> колено -> стопа.
--- hip, foot - мировые точки; poleDir - мировое направление изгиба колена.
--- Возвращает позицию колена.
function WOTW.SolveKnee(hip, foot, poleDir, len1, len2)
    local toFoot = foot - hip
    local d = toFoot:Length()
    if d < 0.001 then
        return hip + Vector(0, 0, len1)
    end
    local dir = toFoot / d
    local maxD = (len1 + len2) * 0.999
    if d > maxD then d = maxD end
    local minD = math.abs(len1 - len2) + 0.001
    if d < minD then d = minD end

    local a = (len1 * len1 - len2 * len2 + d * d) / (2 * d)
    local h2 = len1 * len1 - a * a
    local h = math.sqrt(math.max(h2, 0))

    -- перпендикуляр в сторону pole, ортогональный направлению hip->foot
    local perp = poleDir - dir * poleDir:Dot(dir)
    if perp:LengthSqr() < 0.0001 then
        perp = dir:Cross(UP)
        if perp:LengthSqr() < 0.0001 then perp = dir:Cross(Vector(1, 0, 0)) end
    end
    perp:Normalize()
    return hip + dir * a + perp * h
end

--- Угол, поворачивающий локальную ось Z модели (цилиндр/конус) по dir.
function WOTW.AngleAlignZ(dir)
    local d = Vector(dir)
    if d:LengthSqr() < 0.0001 then return Angle(0, 0, 0) end
    d:Normalize()
    local dot = math.Clamp(UP:Dot(d), -1, 1)
    if dot > 0.9999 then return Angle(0, 0, 0) end
    if dot < -0.9999 then
        local ang = Angle(0, 0, 0)
        local r = ang:RotateAroundAxis(Vector(1, 0, 0), 180)
        return r or ang
    end
    local axis = UP:Cross(d)
    axis:Normalize()
    local ang = Angle(0, 0, 0)
    local deg = math.deg(math.acos(dot))
    local r = ang:RotateAroundAxis(axis, deg)
    return r or ang
end

--- Замер земли вертикальным лучом вниз из точки (x, y).
--- Возвращает pos, normal, entity, hit
function WOTW.TraceGroundAt(x, y, refZ, filter)
    local tr = util.TraceLine({
        start = Vector(x, y, refZ + 900),
        endpos = Vector(x, y, refZ - 3000),
        mask = MASK_SOLID,
        filter = filter,
    })
    if tr.Hit then
        return tr.HitPos, tr.HitNormal, tr.Entity, true
    end
    return Vector(x, y, refZ - 800), UP, nil, false
end
