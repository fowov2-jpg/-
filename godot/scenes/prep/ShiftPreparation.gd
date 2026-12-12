extends "res://ui/Screen.gd"

var prep_tab=0
var notice: Label

func select_prep_tab(n: int):
	app.select_prep_tab(n)

func prep():
	clear("prep")
	header("Подготовка смены","ДЕНЬ 01  •  08:00–16:00",app.district)
	var stats=row(6)
	var c=column(1)
	fill(c)
	c.add_child(label("Бюджет компании",11,MUTED))
	c.add_child(label(money(sim.state.money),23,GREEN))
	stats.add_child(c)
	stats.add_child(inline_label("3 БРИГАДЫ\n6 СОТРУДНИКОВ",12,MUTED))
	root.add_child(stats)
	var tabs=row(5)
	var names=["Экипажи","Персонал","Материалы"]
	for i in range(3):
		var b=button(names[i],select_prep_tab.bind(i),i==prep_tab,44)
		fill(b)
		tabs.add_child(b)
	root.add_child(tabs)
	var list=scroll_content(root)
	if prep_tab==0:
		for cr in sim.state.crews:
			crew_card(list,cr)
	elif prep_tab==1:
		for p in sim.state.employees:
			person_card(list,p)
	else:
		for service in range(3):
			var p=panel(list)
			var h=row(9)
			h.add_child(service_icon(service,32))
			var c2=column(2)
			fill(c2)
			c2.add_child(label(ROLE_SHORT[service],18,COLORS[service]))
			c2.add_child(label("На складе "+str(int(sim.state.stock[service]))+" / 200 комплектов",13))
			h.add_child(c2)
			p.add_child(h)
			var buy=button("Закупить 20 комплектов · "+money(sim.supply_cost(service)),buy_materials.bind(service),true)
			buy.disabled=sim.state.stock[service]>180 or sim.state.money<sim.supply_cost(service)
			p.add_child(buy)
	notice=label("",11,GOLD)
	root.add_child(notice)
	root.add_child(button("НАЧАТЬ СМЕНУ    ›",app.start_game,true,52))
	root.add_child(label("Готовность техники и материалы учитываются при назначении.",11,MUTED))

func crew_card(list: Container, cr: Dictionary):
	var id=int(cr.service)
	var v=sim.state.vehicles[int(cr.vehicle)]
	var m=sim.catalog.models.filter(func(x):return x.id==v.model)[0]
	var card=panel(list,PANEL,LINE,10)
	var h=row(8)
	h.add_child(service_icon(id,24))
	var title=label("Б"+str(int(cr.id)+1)+"   "+ROLE_SHORT[id],17,COLORS[id])
	fill(title)
	h.add_child(title)
	h.add_child(inline_label("Готова",12,GREEN))
	card.add_child(h)
	var body=row(10)
	var pic=image(art(int(cr.vehicle)),72,104)
	body.add_child(pic)
	var detail=column(4)
	fill(detail)
	var model_name=label(m.name,12,MUTED)
	detail.add_child(model_name)
	for member in cr.members:
		var person=sim.state.employees[int(member)]
		var r=row(7)
		r.add_child(portrait(int(member),36,43))
		var c=column(1)
		fill(c)
		c.add_child(label(person.name,13))
		c.add_child(label("Квалификация "+str(int(person.level))+"/5",11,MUTED))
		r.add_child(c)
		detail.add_child(r)
	body.add_child(detail)
	card.add_child(body)
	var meters=row(10)
	meter(meters,"Топливо",v.fuel,GREEN)
	meter(meters,"Состояние",v.condition,COLORS[id])
	card.add_child(meters)
	if v.fuel<100 or v.condition<100:
		var b=button("ТО и заправка · "+money(sim.maintenance_cost(int(cr.vehicle))),maintain.bind(int(cr.vehicle)),false,44)
		b.disabled=sim.state.money<sim.maintenance_cost(int(cr.vehicle))
		card.add_child(b)

func person_card(list: Container, person: Dictionary):
	var p=panel(list)
	var h=row(12)
	h.add_child(portrait(int(person.id),62,74))
	var c=column(4)
	fill(c)
	c.add_child(label(person.name,18))
	c.add_child(label(sim.catalog.roles[int(person.service)],13,COLORS[int(person.service)]))
	c.add_child(label("Стаж "+str(int(sim.catalog.people[int(person.id)][4]))+" лет · ур. "+str(int(person.level))+"/5",12,MUTED))
	meter(c,"Усталость",person.fatigue,GOLD)
	h.add_child(c)
	p.add_child(h)
	# First shift uses a fixed reference repair duration; training will be
	# enabled when the general skill/repair formula is ported.
	p.add_child(label("В составе бригады Б"+str(int(person.service)+1),12,MUTED))

func buy_materials(service: int):
	if sim.procure(service):
		sim.save_game()
		prep()
		notice.text="Материалы поступили на склад"

func maintain(id: int):
	if sim.maintain(id):
		sim.save_game()
		prep()
		notice.text="Машина обслужена"

