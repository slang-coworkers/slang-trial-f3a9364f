// An interface type is existential: a value of that type may hold any type
// that conforms to the interface, and which concrete type a value holds is
// not known during semantic checking. There is therefore no default value
// for an interface-typed object or field, and default-initializing one must
// be diagnosed; a concrete conforming value must be provided instead, or
// the variable must be left uninitialized.

//DIAGNOSTIC_TEST:SIMPLE(diag=CHECK): -target hlsl -entry computeMain -stage compute

interface IHelper
{
    int getVal();
}

struct HelperImpl1 : IHelper
{
    int storedVal;

    int getVal() { return storedVal; }
}

struct HelperImpl2 : IHelper
{
    int storedVal;

    int getVal() { return storedVal + 1; }
}

// An interface-typed variable cannot be default-initialized.
int testDirect(int val)
{
    IHelper ret = { };
//CHECK:          ^ cannot default-initialize a value of interface type 'IHelper'
//CHECK:          ^ interface type 'IHelper' has no default value: the concrete type implementing it cannot be known here. Initialize the value from a concrete type, or leave the variable uninitialized
    return ret.getVal();
}

// An interface-typed field cannot have a default initializer.
struct AggWithDefault
{
    IHelper helper = { };
//CHECK:             ^ cannot default-initialize a value of interface type 'IHelper'
//CHECK:             ^ interface type 'IHelper' has no default value: the concrete type implementing it cannot be known here. Initialize the value from a concrete type, or leave the variable uninitialized
//CHECK:             ^ cannot default-initialize a value of interface type 'IHelper'
//CHECK:             ^ interface type 'IHelper' has no default value: the concrete type implementing it cannot be known here. Initialize the value from a concrete type, or leave the variable uninitialized
}

int testFieldDefault(int val)
{
    AggWithDefault agg = { HelperImpl1(val) };
    return agg.helper.getVal();
}

// Aggregate initialization must provide a value for an interface-typed field.
struct Aggregate
{
    int x;
    IHelper helper;
}

int testAggregate(int val)
{
    Aggregate agg = { };
//CHECK:            ^ cannot default-initialize a value of interface type 'IHelper'
//CHECK:            ^ interface type 'IHelper' has no default value: the concrete type implementing it cannot be known here. Initialize the value from a concrete type, or leave the variable uninitialized
    return agg.x;
}

// The same holds for an interface-typed field reached through inheritance.
struct Base
{
    IHelper helper;
}

struct Derived : Base
/*CHECK:
                 ^^^^ support for inheritance is unstable and will be removed in future language versions, consider using composition instead
       ^ candidate: Derived.init(IHelper, int)
*/
{
    int x;
}

int testInherited(int val)
{
    Derived d = { };
//CHECK:        ^ not enough arguments to call
//CHECK:        ^ not enough arguments to call (got 0, expected 1)
//CHECK:        ^ cannot default-initialize a value of interface type 'IHelper'
//CHECK:        ^ interface type 'IHelper' has no default value: the concrete type implementing it cannot be known here. Initialize the value from a concrete type, or leave the variable uninitialized
    return d.x;
}

// The same holds for arrays of interface-typed elements with too few
// initializers.
int testArray(int val)
{
    IHelper arr[2] = { HelperImpl1(val) };
//CHECK:             ^ cannot default-initialize a value of interface type 'IHelper'
//CHECK:             ^ interface type 'IHelper' has no default value: the concrete type implementing it cannot be known here. Initialize the value from a concrete type, or leave the variable uninitialized
    return arr[0].getVal();
}

// A struct whose interface-typed fields all have concrete initializers can
// still be initialized with fewer arguments than it has fields.
struct AggAllDefaulted
{
    IHelper helper = HelperImpl2(1);
    int y = 2;
}

// Interface-typed values keep working when initialized from a concrete type.
int testValid(int val)
{
    IHelper a = HelperImpl1(val);
    IHelper b = { HelperImpl2(val) };
    IHelper c;
    c = HelperImpl1(val);

    Aggregate agg = { val, HelperImpl2(val) };
    IHelper full[2] = { HelperImpl1(val), HelperImpl2(val) };

    AggAllDefaulted partial = { HelperImpl1(val) };

    return a.getVal() + b.getVal() + c.getVal() + agg.helper.getVal() +
        full[1].getVal() + partial.y;
}

//TEST_INPUT:ubuffer(data=[0 0 0 0], stride=4):out,name=gOutputBuffer
RWStructuredBuffer<int> gOutputBuffer;

[numthreads(4, 1, 1)]
void computeMain(uint3 dispatchThreadID : SV_DispatchThreadID)
{
    uint tid = dispatchThreadID.x;
    int result = testValid(tid);
    gOutputBuffer[tid] = result;
}
