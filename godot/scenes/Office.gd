extends "res://ui/Screen.gd"

var list
var s
var ready_to_edit
var scroll_y=0

func show_page():
	clear("office")
	s=sim.state
	ready_to_edit=s.phase=="prep"
	header(app.SECTIONS[app.section],"ДЕНЬ %d   /   %s   /   %d Б." % [s.day,money(s.money),sim.balance()],app.office.bind(0))
	list=scroll_content(root)
	match app.section:
		1: requests()
		2: crews()
		3: plan()
		4: finance()
	app.navigation(root,app.section)
	list.get_parent().set_deferred("scroll_vertical",scroll_y)

func commit():
	scroll_y=list.get_parent().scroll_vertical
	sim.rebuild()
	var saved=sim.save_game()
	show_page()
	if not saved:
		root.add_child(label("Не удалось сохранить изменения",13,GOLD))

func option(parent,title,cb,enabled=true):
	var b=button(title,cb,false,46)
	b.add_theme_font_size_override("font_size",13)
	b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	b.disabled=not enabled
	parent.add_child(b)

func requests():
	list.add_child(label("В работе  ·  "+str(s.calls.size()),20))
	if s.calls.is_empty():
		list.add_child(label("Ожидаем обращения жителей" if not ready_to_edit else "Начните смену, чтобы принимать обращения.",14,MUTED))
	for c in s.calls:
		var box=panel(list)
		box.add_child(label(c.title,18))
		box.add_child(label("%s  ·  %d мин до срока" % [c.address,c.due-s.minute],13,GOLD))
		var def=sim.catalog.scenarios[c.kind]
		box.add_child(label(def.opening,14))
		if c.has("reply"):
			box.add_child(label(c.reply,14,GREEN))
		var dialog=def.get("dialogue",{}).get(c.get("node","start"),{})
		if c.status=="new" and not ready_to_edit:
			for answer in dialog.get("options",[]):
				option(box,answer.text,respond.bind(c,answer))
		box.add_child(label(c.work_label,13,MUTED))
		option(box,"Показать на карте",locate.bind(c),not ready_to_edit)
	for r in s.results:
		list.add_child(label(("✓ " if r.success else "× ")+r.title,14,GREEN if r.success else GOLD))

func respond(c,answer):
	c.reply=answer.get("reply","")
	c.node=answer.get("next","end")
	if c.node==null:
		c.node="end"
	if answer.get("effect") in ["access","survey"]:
		c.work_minutes=maxi(3,c.work_minutes-2)
	else:
		c.damage_rate*=0.75
	commit()

func locate(c):
	sim.focus(c)
	app.dispatch_screen()
	app.view.call_open=true
	app.view.refresh()
	app.view.keep_incident_visible()

func plan():
	var area=sim.catalog.areas[int(s.region)]
	var p=panel(list)
	p.add_child(label(area.name+" область",20))
	p.add_child(label(sim.group().name+" район   ·   смен "+str(int(sim.record().shifts)),14))
	meter(p,"Доверие",sim.trust(),GREEN)
	p.add_child(label("Договоры %d / %d   ·   +3 места за 20 баллов района" % [s.houses.size(),sim.limit()],13,MUTED))
	option(p,"Заключить договор   ·   65 000 ₽",change.bind(sim.contract),ready_to_edit and s.houses.size()<sim.limit() and sim.trust()>=65 and sim.record().shifts>0 and s.money>=65000)
	p.add_child(label("Для расширения закройте заявки, сохраните доверие от 65% и завершите смену.",13,MUTED))
	option(p,"Новый район   ·   %d б. и 90 000 ₽" % sim.district_price(),change.bind(sim.expand.bind(false)),sim.can_expand(false))
	p.add_child(label("2 смены в районе и остаток от 25 000 ₽",12,MUTED))
	option(p,"Новая область   ·   %d б." % sim.area_price(),change.bind(sim.expand.bind(true)),sim.can_expand(true))
	p.add_child(label("3 района и 6 смен в последней области",12,MUTED))
	list.add_child(label("Территории",19))
	for a in sim.catalog.areas:
		var n=int(a.id)
		if n>=s.areas.size():
			list.add_child(label("○   "+a.name+" область",13,MUTED))
			continue
		var box=panel(list)
		box.add_child(label(a.name+" область",16,GREEN))
		for i in range(s.areas[n].size()):
			option(box,a.groups[i].name+" район",change.bind(sim.move.bind(n,i)),sim.can_move() and (n!=s.region or i!=s.district))
	list.add_child(label("Цели компании",19))
	for g in sim.catalog.objectives:
		list.add_child(label(("✓ " if s.goals.has(g.id) else "○ ")+g.title+"   ·   "+money(g.cash),14,GREEN if s.goals.has(g.id) else WHITE))
		list.add_child(label(g.detail,12,MUTED))
	list.add_child(label("Дома и профилактика",19))
	for h in s.houses:
		var box=panel(list)
		box.add_child(label(sim.catalog.homes[int(h.id)].name,16))
		for k in ["water","electric","structure"]:
			var title={"water":"Вода","electric":"Электрика","structure":"Конструкции"}[k]
			option(box,"%s  %d%%   ·   Профилактика 8 000 ₽" % [title,h[k]],prevent.bind(h,k),ready_to_edit and s.money>=8000 and h.prevention[k]<s.day)

func change(cb):
	if cb.call():
		scroll_y=0
		list.get_parent().scroll_vertical=0
		commit()

func prevent(h,k):
	h[k]=mini(100,h[k]+20)
	h.prevention[k]=s.day+3
	s.care=true
	s.money-=8000
	commit()

func crews():
	var p=panel(list)
	p.add_child(label("Диспетчеры",18))
	p.add_child(label("Помощник обрабатывает простые обращения через 6 минут. Открывается за 60 заработанных баллов.",13,MUTED))
	option(p,"Отключить помощника" if s.assistant else "Включить   ·   2 500 ₽ за смену",toggle,ready_to_edit and s.points>=60)
	for cr in s.crews:
		var id=int(cr.id)
		var box=panel(list)
		box.add_child(label("Б%d   ·   %s   /   %s" % [id+1,ROLE_SHORT[int(cr.service)],STATUS[cr.status]],16,COLORS[int(cr.service)]))
		box.add_child(label(sim.model_of(s.vehicles[int(cr.vehicle)]).name,14))
		if ready_to_edit:
			option(box,"Разрешить автовыезд" if s.reserved.has(id) else "Только ручное назначение",reserve.bind(id),s.assistant)
		else:
			option(box,"Найти бригаду",follow.bind(id))
	if not ready_to_edit:
		return
	list.add_child(label("Сотрудники",19))
	for person in s.employees:
		option(list,"%s   ·   ур. %d   /   Учить за %s" % [person.name,person.level,money(12000*person.level)],train.bind(person),person.level<5 and s.money>=12000*person.level and available(person))
	for service in range(3):
		option(list,"Нанять   ·   "+ROLE_SHORT[service]+"   /   22 000 ₽",hire.bind(service),s.employees.size()<24 and s.money>=22000)
		option(list,"Создать бригаду   ·   "+ROLE_SHORT[service],form.bind(service),free_people(service).size()>=2 and free_vehicle()>=0)
	list.add_child(label("Гараж   ·   "+str(s.vehicles.size())+" / 12",19))
	for v in s.vehicles:
		if not s.crews.any(func(cr):return cr.vehicle==v.id):
			var b=panel(list)
			b.add_child(label(sim.model_of(v).name,16))
			for cr in s.crews:
				option(b,"Назначить Б%d" % (cr.id+1),equip.bind(cr,v),cr.status=="idle")
	for m in sim.catalog.models:
		var need={"lift":90,"tipper":140,"crane":220}.get(m.get("kind",""),0)
		var box=panel(list)
		box.add_child(label(m.name,16))
		box.add_child(label("Скорость ×%.2f   ·   Груз %d   ·   %s/день" % [m.speed,m.capacity,money(m.upkeep)],12,MUTED))
		option(box,"Купить   ·   "+money(m.price) if s.points>=need else "Доступно с %d баллов" % need,buy.bind(m),s.vehicles.size()<12 and s.points>=need and s.money>=m.price)

func follow(id):
	app.dispatch_screen()
	app.view.select_crew(id)
	app.view.focus_selected()

func toggle():
	s.assistant=not s.assistant
	commit()

func reserve(id):
	if s.reserved.has(id):
		s.reserved.erase(id)
	else:
		s.reserved.append(id)
	commit()

func available(p):
	var id=sim.employee_crew(p.id)
	return id<0 or s.crews[id].status=="idle"

func train(p):
	s.money-=12000*p.level
	p.level+=1
	commit()

func hire(service):
	var pool=sim.catalog.people.filter(func(p):return p[1]==service)
	var id=s.employees.size()
	s.employees.append({"id":id,"name":pool[id%pool.size()][0],"service":service,"level":1,"fatigue":0})
	s.money-=22000
	commit()

func free_people(service):
	return s.employees.filter(func(p):return p.service==service and sim.employee_crew(p.id)<0)

func free_vehicle():
	for v in s.vehicles:
		if not s.crews.any(func(cr):return cr.vehicle==v.id):
			return int(v.id)
	return -1

func form(service):
	var people=free_people(service)
	var cr=sim.catalog.initial.crews[service].duplicate(true)
	cr.id=s.crews.size()
	cr.vehicle=free_vehicle()
	cr.members=[people[0].id,people[1].id]
	s.crews.append(cr)
	commit()

func equip(cr,v):
	cr.vehicle=v.id
	commit()

func buy(m):
	s.money-=m.price
	s.vehicles.append({"id":s.vehicles.size(),"model":m.id,"fuel":100,"condition":100})
	commit()

func finance():
	list.add_child(label("Баланс компании",14,MUTED))
	list.add_child(label(money(s.money),32,GREEN))
	var box=panel(list)
	box.add_child(label("Прогноз без заявок",18))
	box.add_child(label("Договоры   +"+money(sim.catalog.contracts),15,GREEN))
	box.add_child(label("Расходы   −"+money(sim.catalog.expenses),15,GOLD))
	box.add_child(label("Итого   "+money(sim.catalog.contracts-sim.catalog.expenses),18))
	box.add_child(label("В расходах учтены зарплаты, техника, обслуживание домов, помощник и 92% доходов переданных районов.",13,MUTED))
	for i in range(s.history.size()-1,-1,-1):
		var h=s.history[i]
		list.add_child(label("День %d   ·   %s   ·   Доверие %d%%" % [h.day,money(h.money),h.trust],14))
