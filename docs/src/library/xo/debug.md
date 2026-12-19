# Debugging and validation

## Class debug view

```bash
xo_debug_classes       # indent 4
xo_debug_classes 2     # indent 2
```

`xo_debug_classes` builds a temporary local tree and prints it with `x_dump`. It
does not modify class objects, the inheritance tree, method tables, or caches;
the debug tree is discarded after printing.

The output has these sections:

```text
{Base}
  {@META}       SUP / FLT / CLS / OBJMIX / MIX
  {@ATTRIBUTES} effective user fields
  {@FUNCTIONS}  effective methods
  {@MIXINS}     class-level mixins
{__MIXINS}
  {M_Foo}
    {@FUNCTIONS}
      foo => own
```

`{@ATTRIBUTES}` lists inherited fields too, but does not record which ancestor
defined them. Nested objects and arrays are preserved. A class field named
`META`, `ATTRIBUTES`, `FUNCTIONS`, or `MIXINS` cannot collide with these debug
sections because the framework uses the wrapped `{@...}` names.

This is a debugging tool, not a structure for tight loops. A full game dump is
large and takes noticeable time; do not call it from the game loop.

## Other views

```bash
xo_dump_inher_chain Enemy     # raw inheritance dump
xo_class_methods_print Enemy # compact method list
```

## Class registration checks

The test suite exercises registration checks. A debug initialization rejects:

```text
a method function that is missing from its registry
a duplicate method name
a flat class declared as a template
a tree class declared as an array
a child that lists a method it does not define
```

Run the object-system tests after changing class declarations or mixin
registration. The current environment is also exercised through the service
tests and the game startup path.

## When a field is missing

Check these in order:

1. Is the field declared in the class template or flat class array?
2. Is the class registered in the correct `XO_CLASS_*` table?
3. Does the method use the wrapped `{field}$X` key for a tree class or plain
   `field` for a flat class?
4. Did `xo_init` run after the class was registered?
5. Does registration validation report a duplicate or missing method?

For the full rules, see
[`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md#the-xo-object-system).
