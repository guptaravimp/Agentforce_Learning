public with sharing class CYN_CurrencyRateService {


    public CYN_CurrencyRateService() {

    }

    public class ConversionResponse{
        public String result;
        public Decimal conversion_result;
    }

    public class CurrencyConverterRequest {
        @InvocableVariable(required=true description='Source currency code (e.g., USD)')
        public String fromCurrency;

        @InvocableVariable(required=true description='Target currency code (e.g., INR)')
        public String tocurrency;

        @InvocableVariable(required=true description='Amount to convert')
        public Decimal Amount;
    }
   

    public class CurrencyResponse{

        @InvocableVariable( description='Converted Amount')
        public Decimal convertedAmount;

    }

    @InvocableMethod(callout=true 
        label='Currency Converter'
        description='Converts currency from one currency to another currency'
        )
    public static List<CurrencyResponse> getcurrencyconvertedAmount(List<CurrencyConverterRequest>req){

          
         string endPoint='https://v6.exchangerate-api.com/v6/8329d0efd4a5aa2b9a258928/pair/'+req[0].fromCurrency+'/'+req[0].tocurrency+'/'+req[0].Amount;
         
         CurrencyResponse res=new CurrencyResponse();

         Http htp=new Http();
         HttpRequest request=new HttpRequest();
         request.setEndpoint(endPoint);
         request.setMethod('GET');
         try{
            HttpResponse response=htp.send(request);
           
            if(response.getStatusCode()==200){

                
                  ConversionResponse conres=(ConversionResponse)JSON.deserialize(response.getBody(), ConversionResponse.class);

                  if(conres!=null && conres.result=='success'){
                   
                    res.convertedAmount=conres.conversion_result;
                   
                  }
            }
         }
        catch(Exception e){
            // log error 
        }


        return new List<CurrencyResponse>{res};
    }
}