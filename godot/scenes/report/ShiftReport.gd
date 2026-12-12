extends "res://ui/Screen.gd"

func report():
	clear("report")
	header("Итоги смены","ДЕНЬ 01  •  16:00",app.menu)
	var success=sim.state.results.filter(func(r):return r.success).size()
	var hero=panel(root,Color("#16382e"),Color("#427c63"),16)
	hero.add_child(label("СМЕНА ЗАВЕРШЕНА",12,GREEN))
	hero.add_child(label(str(success)+" / 3",44))
	hero.add_child(label("Выполнено заявок",14,MUTED))
	hero.add_child(label("Баланс  "+money(sim.state.money),22,GREEN))
	hero.add_child(label("Баллы развития  +"+str(int(sim.state.points)),14))
	var list=scroll_content(root)
	for r in sim.state.results:
		var p=panel(list)
		var h=row(10)
		h.add_child(icon("check" if r.success else "warning",28))
		var c=column(3)
		fill(c)
		c.add_child(label(r.title,16))
		c.add_child(label(("Завершено" if r.success else "Не выполнено")+(" · просрочено" if r.late else "")+" · ущерб "+money(r.damage),12,MUTED))
		h.add_child(c)
		p.add_child(h)
	root.add_child(label("Нативная версия пока ограничена первой сменой.",12,MUTED))
	root.add_child(button("В ГЛАВНОЕ МЕНЮ",app.menu,true,52))

