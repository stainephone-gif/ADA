--  Шкатулка на экране: гребёнка слева, развёртка валика справа,
--  внизу — число, которое сейчас звучит.

package Box is

   Seconds_Per_Step : constant := 0.5;

   --  Position — угол валика в шагах, 0.0 .. 360.0.
   procedure Draw (Position : Float);

end Box;
